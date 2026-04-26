output "s3_bucket_id" {
  value = aws_s3_bucket.data_pipeline.id
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.data_pipeline.arn
}

output "s3_bucket_regional_domain_name" {
  value = aws_s3_bucket.data_pipeline.bucket_regional_domain_name
}

output "glue_script_s3_path" {
  value = "s3://${aws_s3_bucket.data_pipeline.bucket}/scripts/api_to_postgres_etl.py"
}

output "rds_instance_id" {
  value = aws_db_instance.postgres.id
}

output "rds_instance_arn" {
  value = aws_db_instance.postgres.arn
}

output "rds_address" {
  value = aws_db_instance.postgres.address
}

output "rds_endpoint" {
  value = aws_db_instance.postgres.endpoint
}

output "rds_port" {
  value = aws_db_instance.postgres.port
}

output "rds_db_name" {
  value = aws_db_instance.postgres.db_name
}

output "rds_username" {
  value = aws_db_instance.postgres.username
}

output "glue_job_id" {
  value = aws_glue_job.api_to_postgres_etl.id
}

output "glue_job_arn" {
  value = aws_glue_job.api_to_postgres_etl.arn
}

output "glue_connection_name" {
  value = aws_glue_connection.postgres.name
}

output "glue_connection_arn" {
  value = aws_glue_connection.postgres.arn
}

output "glue_role_arn" {
  value = aws_iam_role.glue.arn
}

output "glue_role_name" {
  value = aws_iam_role.glue.name
}
