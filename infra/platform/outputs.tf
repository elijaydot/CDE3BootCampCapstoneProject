output "redshift_host" {
  value = aws_redshiftserverless_workgroup.main.endpoint[0].address
}

output "redshift_secret_arn" {
  value = aws_redshiftserverless_namespace.main.admin_password_secret_arn
}

output "redshift_copy_role_arn" {
  value = aws_iam_role.redshift_copy.arn
}