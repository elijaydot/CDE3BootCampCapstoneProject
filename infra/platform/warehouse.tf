resource "aws_redshiftserverless_namespace" "main" {
  namespace_name        = "cdebite"
  db_name               = "cdebite"
  admin_username        = "cdebite_admin"
  manage_admin_password = true # AWS creates and stores the password in Secrets Manager
  iam_roles             = [aws_iam_role.redshift_copy.arn]

  depends_on = [aws_iam_role_policy.read_lake]
}

resource "aws_redshiftserverless_workgroup" "main" {
  workgroup_name      = "cdebite"
  namespace_name      = aws_redshiftserverless_namespace.main.namespace_name
  base_capacity       = 4
  subnet_ids          = aws_subnet.warehouse[*].id
  security_group_ids  = [aws_security_group.warehouse.id]
  publicly_accessible = true # still limited to your IP by the security group

  depends_on = [aws_internet_gateway.main, aws_route_table_association.warehouse]
}

# Safety net: compute is switched off for the day if usage ever runs away.
resource "aws_redshiftserverless_usage_limit" "daily" {
  resource_arn  = aws_redshiftserverless_workgroup.main.arn
  usage_type    = "serverless-compute"
  amount        = 20
  period        = "daily"
  breach_action = "deactivate"
}