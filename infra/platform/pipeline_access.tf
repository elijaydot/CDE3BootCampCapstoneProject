# ---------------------------------------------------------------------------
# Least-privilege identity for the pipeline + a monthly cost guard-rail.
#
# Why: the pipeline (extractors, dbt, Airflow) should NOT run with the
# AdministratorAccess user that built the infrastructure. This user can only:
#   1. read/write the raw lake bucket
#   2. read the Redshift admin secret (so dbt can connect)
# The access key is created by hand in the console on purpose, so the secret
# never lands in the Terraform state file.
# ---------------------------------------------------------------------------

variable "budget_email" {
  description = "Email address that receives cost alerts."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly cost limit in USD before alerts fire."
  type        = number
  default     = 25
}

resource "aws_iam_user" "pipeline" {
  name = "cdebite-pipeline"
  tags = {
    purpose = "runs the CDEBite data pipeline"
  }
}

data "aws_iam_policy_document" "pipeline" {
  statement {
    sid       = "ListLakeBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.lake.arn]
  }

  statement {
    sid       = "ReadWriteLakeObjects"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.lake.arn}/*"]
  }

  statement {
    sid       = "ReadWarehouseCredentials"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [aws_redshiftserverless_namespace.main.admin_password_secret_arn]
  }
}

resource "aws_iam_user_policy" "pipeline" {
  name   = "cdebite-pipeline-access"
  user   = aws_iam_user.pipeline.name
  policy = data.aws_iam_policy_document.pipeline.json
}

resource "aws_budgets_budget" "monthly" {
  name         = "cdebite-monthly-cost"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}

output "pipeline_user_name" {
  value = aws_iam_user.pipeline.name
}
