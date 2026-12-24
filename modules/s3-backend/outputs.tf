output "bucket_url" {
  description = "S3 URI for the state bucket."
  value       = "s3://${aws_s3_bucket.state.bucket}"
}

output "table_name" {
  value = aws_dynamodb_table.locks.name
}
