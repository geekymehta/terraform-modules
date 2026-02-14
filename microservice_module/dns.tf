# Create Cloudflare DNS records for explicit non-environment host headers
resource "cloudflare_record" "explicit_hosts" {
  for_each = var.create_cloudflare_dns_records ? toset(local.non_env_host_headers) : []

  zone_id = data.cloudflare_zone.zone[0].id
  name    = each.value
  content = var.alb_hostname
  type    = "CNAME"
  ttl     = 1
  # Set proxied = false for embeddings domains (to use ACM certificate)
  # Set proxied = true for other domains (to use Cloudflare certificate)
  proxied         = length(regexall("embeddings", each.value)) == 0
  allow_overwrite = true

  lifecycle {
    ignore_changes = [
      # Ignore differences in how Cloudflare stores the record
      ttl,
    ]
  }
}

data "cloudflare_zone" "zone" {
  # Create if either DNS records or certificates are needed
  count = ((var.create_cloudflare_dns_records && length(local.non_env_host_headers) > 0) || (var.create_acm_certificates && length(var.host_header) > 0)) ? 1 : 0
  name  = local.apex_domain
}
