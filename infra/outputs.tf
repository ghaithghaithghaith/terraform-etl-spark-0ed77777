output "scripts_bucket_name" {
  value = aws_s3_bucket.scripts.id
}

output "scripts_bucket_arn" {
  value = aws_s3_bucket.scripts.arn
}

output "scripts_bucket_domain_name" {
  value = aws_s3_bucket.scripts.bucket_domain_name
}

output "output_bucket_name" {
  value = aws_s3_bucket.output.id
}

output "output_bucket_arn" {
  value = aws_s3_bucket.output.arn
}

output "output_bucket_domain_name" {
  value = aws_s3_bucket.output.bucket_domain_name
}

output "glue_role_name" {
  value = aws_iam_role.glue.name
}

output "glue_role_arn" {
  value = aws_iam_role.glue.arn
}

output "glue_job_name" {
  value = aws_glue_job.api_transform.id
}

output "glue_job_arn" {
  value = aws_glue_job.api_transform.arn
}

output "glue_test_script_s3_arn" {
  value = aws_s3_object.glue_test_script.arn
}

output "glue_test_script_version_id" {
  value = aws_s3_object.glue_test_script.version_id
}
