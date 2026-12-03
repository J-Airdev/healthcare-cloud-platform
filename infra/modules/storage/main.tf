# ---------------------------------------------------------------------------
# S3 storage — Task D of the brief.
#
#   documents : medical documents; SSE-KMS; uploads via presigned URLs
#   reports   : generated activity reports; SSE-KMS; expire automatically
#   static    : public web assets served ONLY through CloudFront (edge module)
#
# Settings shared by all three buckets use for_each over local.buckets, so
# each setting is written once. for_each creates one resource per map key:
#   aws_s3_bucket.this["documents"], aws_s3_bucket.this["reports"], ...
# ---------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

locals {
  buckets = {
    documents = { kms = true }
    reports   = { kms = true }
    static    = { kms = false } # CloudFront reads it; not sensitive data
  }

  # Buckets whose policy is set here; the static bucket's policy lives in the
  # edge module because it must name the CloudFront distribution.
  private_buckets = { for k, v in local.buckets : k => v if k != "static" }
}

resource "aws_s3_bucket" "this" {
  for_each = local.buckets

  # e.g. healthcare-platform-dev-documents-123456789012 (globally unique)
  bucket        = "${var.name}-${each.key}-${data.aws_caller_identity.current.account_id}"
  force_destroy = var.force_destroy

  tags = { Name = "${var.name}-${each.key}" }
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = aws_s3_bucket.this # iterate over the buckets just created

  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id
  rule {
    object_ownership = "BucketOwnerEnforced" # ACLs disabled; IAM policies only
  }
}

resource "aws_s3_bucket_versioning" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id
  versioning_configuration {
    status = "Enabled" # recover overwritten or deleted objects
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = local.buckets

  bucket = aws_s3_bucket.this[each.key].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = each.value.kms ? "aws:kms" : "AES256"
      kms_master_key_id = each.value.kms ? var.kms_key_arn : null
    }
    # S3 Bucket Keys cut KMS requests (and cost) by up to 99%.
    bucket_key_enabled = each.value.kms
  }
}

# Deny any request not made over HTTPS.
data "aws_iam_policy_document" "tls_only" {
  for_each = local.private_buckets

  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.this[each.key].arn,
      "${aws_s3_bucket.this[each.key].arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "tls_only" {
  for_each = local.private_buckets

  bucket = aws_s3_bucket.this[each.key].id
  policy = data.aws_iam_policy_document.tls_only[each.key].json

  depends_on = [aws_s3_bucket_public_access_block.this]
}

# ---------------------------------------------------------------------------
# Lifecycle rules (cost control and data retention)
# ---------------------------------------------------------------------------
resource "aws_s3_bucket_lifecycle_configuration" "documents" {
  bucket = aws_s3_bucket.this["documents"].id

  # Uploads that were never validated (abandoned or failed) are removed.
  rule {
    id     = "expire-unprocessed-uploads"
    status = "Enabled"
    filter {
      prefix = "incoming/"
    }
    expiration {
      days = 1
    }
  }

  # Rejected files are kept for 30 days for investigation, then removed.
  rule {
    id     = "expire-quarantine"
    status = "Enabled"
    filter {
      prefix = "quarantine/"
    }
    expiration {
      days = 30
    }
  }

  # Validated documents move to cheaper storage classes as they age.
  # Objects under 128 KB are not moved: IA would cost more for them.
  rule {
    id     = "tier-clean-documents"
    status = "Enabled"
    filter {
      prefix = "clean/"
    }
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
    transition {
      days          = 90
      storage_class = "GLACIER_IR" # Glacier Instant Retrieval: still millisecond access
    }
  }

  # Old versions and failed multipart uploads, bucket-wide.
  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_days
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

resource "aws_s3_bucket_lifecycle_configuration" "reports" {
  bucket = aws_s3_bucket.this["reports"].id

  rule {
    id     = "expire-reports"
    status = "Enabled"
    filter {}
    expiration {
      days = var.report_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

resource "aws_s3_bucket_lifecycle_configuration" "static" {
  bucket = aws_s3_bucket.this["static"].id

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

# ---------------------------------------------------------------------------
# CORS: lets a browser on our own site PUT/GET documents with presigned URLs.
# Not needed for curl, the CLI or server-side code.
# ---------------------------------------------------------------------------
resource "aws_s3_bucket_cors_configuration" "documents" {
  count = length(var.cors_allowed_origins) > 0 ? 1 : 0

  bucket = aws_s3_bucket.this["documents"].id

  cors_rule {
    allowed_methods = ["GET", "PUT"]
    allowed_origins = var.cors_allowed_origins
    allowed_headers = ["*"]
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}
