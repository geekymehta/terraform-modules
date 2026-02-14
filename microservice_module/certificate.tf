# Create ACM certificates for domains specified in host_header when create_acm_certificates is enabled
# Create one certificate per unique domain in host_header
resource "aws_acm_certificate" "service_certificates" {
  for_each = var.create_acm_certificates && length(var.host_header) > 0 ? toset(var.host_header) : []

  domain_name       = each.value
  validation_method = "DNS"

  tags = {
    Name = local.service_name
  }
}

# Add CNAME records on Cloudflare DNS for validating the certificates
resource "cloudflare_record" "certificate_validation" {
  for_each = var.create_acm_certificates && length(var.host_header) > 0 ? merge([
    for cert_key, cert in aws_acm_certificate.service_certificates : {
      for dvo in cert.domain_validation_options : "${cert_key}-${dvo.domain_name}" => {
        name  = dvo.resource_record_name
        value = dvo.resource_record_value
        type  = dvo.resource_record_type
      }
    }
  ]...) : {}

  zone_id         = data.cloudflare_zone.zone[0].id
  name            = each.value.name
  content         = each.value.value
  type            = each.value.type
  ttl             = 1
  allow_overwrite = true

  depends_on = [aws_acm_certificate.service_certificates]
}

# Wait for the certificates to be validated
resource "aws_acm_certificate_validation" "certificate_validation" {
  for_each = var.create_acm_certificates && length(var.host_header) > 0 ? aws_acm_certificate.service_certificates : {}

  certificate_arn = each.value.arn

  validation_record_fqdns = [
    for dvo in each.value.domain_validation_options : dvo.resource_record_name
  ]

  depends_on = [cloudflare_record.certificate_validation]
}

# Attach certificates to the HTTPS listener
# ALB will automatically select the correct certificate based on SNI
resource "aws_lb_listener_certificate" "service_certificates" {
  for_each = var.create_acm_certificates && length(var.host_header) > 0 ? aws_acm_certificate_validation.certificate_validation : {}

  listener_arn    = data.aws_lb_listener.https_listener.arn
  certificate_arn = each.value.certificate_arn
}

