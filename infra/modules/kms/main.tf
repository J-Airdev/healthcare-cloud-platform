# ---------------------------------------------------------------------------
# Customer-managed KMS key for patient data: RDS storage, the RDS master
# password secret, and the documents and reports buckets.
#
# Why a customer-managed key instead of the free AWS-managed keys?
#   - You control the key policy and can revoke access in one place.
#   - Every use of the key is recorded in CloudTrail against THIS key.
#   - Deleting the key makes all data encrypted with it unreadable
#     ("crypto-shredding"), useful for decommissioning.
# Cost: USD 1/month, pro-rated hourly; nothing while scheduled for deletion.
# ---------------------------------------------------------------------------

resource "aws_kms_key" "data" {
  description             = "Encrypts patient data for ${var.name}"
  enable_key_rotation     = true # new key material every year; old data still decrypts
  rotation_period_in_days = 365
  deletion_window_in_days = var.deletion_window_in_days

  # No `policy` argument: AWS applies the default key policy, which lets
  # IAM policies in this account decide who may use the key.

  tags = { Name = "${var.name}-data-key" }
}

# A readable name for the key, e.g. alias/healthcare-platform-dev-data
resource "aws_kms_alias" "data" {
  name          = "alias/${var.name}-data"
  target_key_id = aws_kms_key.data.key_id
}
