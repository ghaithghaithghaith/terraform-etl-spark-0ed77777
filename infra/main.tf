terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.5"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

resource "random_string" "suffix" {
  length  = 18
  upper   = false
  special = false
}

resource "aws_s3_bucket" "scripts" {
  bucket        = "${var.scripts_bucket_base_name}-${random_string.suffix.result}"
  force_destroy = true

  tags = {
    Name        = "${var.scripts_bucket_base_name}-${random_string.suffix.result}"
    Environment = var.environment
    Purpose     = "glue-scripts"
  }
}

resource "aws_s3_bucket" "output" {
  bucket        = "${var.output_bucket_base_name}-${random_string.suffix.result}"
  force_destroy = true

  tags = {
    Name        = "${var.output_bucket_base_name}-${random_string.suffix.result}"
    Environment = var.environment
    Purpose     = "glue-output"
  }
}

resource "aws_s3_bucket_versioning" "scripts" {
  bucket = aws_s3_bucket.scripts.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "output" {
  bucket = aws_s3_bucket.output.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "scripts" {
  bucket = aws_s3_bucket.scripts.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "output" {
  bucket = aws_s3_bucket.output.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "local_file" "glue_test_script" {
  filename = "${path.module}/glue_test_script.py"
  content  = <<-EOF
print("Hello from TEST script")
EOF
}

resource "aws_s3_object" "glue_test_script" {
  bucket       = aws_s3_bucket.scripts.id
  key          = "scripts/glue_test_script.py"
  source       = local_file.glue_test_script.filename
  content_type = "text/x-python"
  etag         = filemd5(local_file.glue_test_script.filename)
}

data "aws_iam_policy_document" "glue_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["glue.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "glue" {
  name               = "${var.glue_role_base_name}-${random_string.suffix.result}"
  assume_role_policy = data.aws_iam_policy_document.glue_assume_role.json

  tags = {
    Name        = "${var.glue_role_base_name}-${random_string.suffix.result}"
    Environment = var.environment
  }
}

resource "aws_iam_role_policy" "glue_s3_access" {
  name = "${var.glue_role_policy_base_name}-${random_string.suffix.result}"
  role = aws_iam_role.glue.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowReadScriptsBucket"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.scripts.arn,
          "${aws_s3_bucket.scripts.arn}/*"
        ]
      },
      {
        Sid    = "AllowWriteOutputBucket"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:DeleteObject"
        ]
        Resource = [
          aws_s3_bucket.output.arn,
          "${aws_s3_bucket.output.arn}/*"
        ]
      },
      {
        Sid    = "AllowGlueLogging"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_glue_job" "api_transform" {
  name              = "${var.glue_job_base_name}-${random_string.suffix.result}"
  role_arn          = aws_iam_role.glue.arn
  glue_version      = "5.0"
  max_retries       = 0
  timeout           = 60
  number_of_workers = 2
  worker_type       = "G.1X"
  execution_class   = "STANDARD"

  command {
    name            = "glueetl"
    python_version  = "3"
    script_location = "s3://${aws_s3_bucket.scripts.bucket}/scripts/glue_test_script.py"
  }

  default_arguments = {
    "--job-language"                     = "python"
    "--enable-continuous-cloudwatch-log" = "true"
    "--enable-continuous-log-filter"     = "true"
    "--enable-metrics"                   = ""
    "--TempDir"                          = "s3://${aws_s3_bucket.scripts.bucket}/temp/"
    "--output_path"                      = "s3://${aws_s3_bucket.output.bucket}/transformed/"
    "--api_source_url"                   = var.api_source_url
  }

  depends_on = [
    aws_s3_object.glue_test_script,
    aws_iam_role_policy.glue_s3_access,
    aws_s3_bucket_versioning.scripts,
    aws_s3_bucket_versioning.output,
    aws_s3_bucket_server_side_encryption_configuration.scripts,
    aws_s3_bucket_server_side_encryption_configuration.output
  ]

  tags = {
    Name        = "${var.glue_job_base_name}-${random_string.suffix.result}"
    Environment = var.environment
  }
}
