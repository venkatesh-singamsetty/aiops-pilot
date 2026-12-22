# Supports both:
# - Reusing an existing Route 53 Hosted Zone (create_route53_zone = false, default)
# - Creating a brand-new Hosted Zone for users cloning this repo (create_route53_zone = true)

resource "aws_route53_zone" "created" {
  #checkov:skip=CKV2_AWS_38:Optional hosted zone (disabled by default); DNSSEC requires a $1/mo KMS CMK
  #checkov:skip=CKV2_AWS_39:Optional hosted zone (disabled by default); Route 53 query logging incurs CloudWatch ingestion cost
  count = var.create_route53_zone ? 1 : 0
  name  = var.domain_name

  tags = {
    Name = "${var.name_prefix}-hosted-zone"
  }
}

data "aws_route53_zone" "existing" {
  count        = var.create_route53_zone ? 0 : 1
  name         = "${var.domain_name}."
  private_zone = false
}

locals {
  route53_zone_id = var.create_route53_zone ? aws_route53_zone.created[0].zone_id : data.aws_route53_zone.existing[0].zone_id
}

# Free wildcard ACM TLS certificate covering ALL 5 HTTPS URLs
# (aiops, jenkins, argocd, grafana, prometheus.<domain_name>) + any future controllers at $0 extra cost
resource "aws_acm_certificate" "wildcard" {
  #checkov:skip=CKV2_AWS_71:Single free wildcard cert intentionally covers all 5 platform subdomains on 1 shared ALB
  domain_name       = "*.${var.domain_name}"
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.name_prefix}-wildcard-tls"
  }
}

resource "aws_route53_record" "wildcard_cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.wildcard.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = local.route53_zone_id
}

resource "aws_acm_certificate_validation" "wildcard" {
  certificate_arn         = aws_acm_certificate.wildcard.arn
  validation_record_fqdns = [for record in aws_route53_record.wildcard_cert_validation : record.fqdn]
}
