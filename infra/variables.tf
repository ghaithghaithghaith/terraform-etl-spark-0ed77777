variable "aws_region" {
  type = string
}

variable "environment" {
  type = string
}

variable "scripts_bucket_base_name" {
  type = string
}

variable "output_bucket_base_name" {
  type = string
}

variable "glue_role_base_name" {
  type = string
}

variable "glue_role_policy_base_name" {
  type = string
}

variable "glue_job_base_name" {
  type = string
}

variable "api_source_url" {
  type      = string
  sensitive = true
}
