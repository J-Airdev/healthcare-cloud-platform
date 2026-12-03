# ---------------------------------------------------------------------------
# CloudFront: the single HTTPS entry point (docs/architecture/02 §2.2).
#
# Phase 3: serves static files from a PRIVATE S3 bucket. CloudFront signs its
#          requests to S3 with Origin Access Control (OAC); the bucket policy
#          only accepts requests signed by THIS distribution.
# Phase 4: the ALB is added as a second origin for the API.
# ---------------------------------------------------------------------------

# AWS-managed policies, looked up by name instead of hard-coding their IDs.
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_response_headers_policy" "security_headers" {
  name = "Managed-SecurityHeadersPolicy" # HSTS, X-Frame-Options, X-Content-Type-Options, ...
}

resource "aws_cloudfront_origin_access_control" "static" {
  name                              = "${var.name}-static-oac"
  description                       = "CloudFront access to the private static bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "this" {
  enabled             = true
  comment             = "${var.name} entry point"
  price_class         = var.price_class
  http_version        = "http2and3"
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  origin {
    origin_id                = "static-s3"
    domain_name              = var.static_bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.static.id
  }

  default_cache_behavior {
    target_origin_id           = "static-s3"
    viewer_protocol_policy     = "redirect-to-https" # http:// visitors are sent to https://
    allowed_methods            = ["GET", "HEAD"]
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = data.aws_cloudfront_cache_policy.caching_optimized.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security_headers.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # Free *.cloudfront.net certificate until a custom domain is bought (Phase 6).
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = { Name = "${var.name}-cdn" }
}

# Static bucket policy: allow THIS distribution to read objects, deny non-TLS.
data "aws_iam_policy_document" "static" {
  statement {
    sid       = "AllowCloudFrontRead"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${var.static_bucket_arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    # Without this condition, ANY CloudFront distribution (including someone
    # else's) could read the bucket.
    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.this.arn]
    }
  }

  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      var.static_bucket_arn,
      "${var.static_bucket_arn}/*",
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

resource "aws_s3_bucket_policy" "static" {
  bucket = var.static_bucket_id
  policy = data.aws_iam_policy_document.static.json
}
