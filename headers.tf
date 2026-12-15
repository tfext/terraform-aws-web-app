locals {
  security_headers        = var.security_headers
  content_security_policy = try(var.security_headers.content_security_policy, null)

  # CloudFront's security headers have no report-only Content-Security-Policy, so a report-only
  # policy is sent as a custom header instead
  security_custom_headers = local.security_headers == null ? {} : merge(
    local.security_headers.custom_headers,
    local.content_security_policy != null && try(local.content_security_policy.report_only, false) ? {
      "Content-Security-Policy-Report-Only" = local.content_security_policy.policy
    } : {},
  )
}

resource "aws_cloudfront_response_headers_policy" "app" {
  count = local.security_headers == null ? 0 : 1

  name    = "${var.name}-security-headers"
  comment = "Security headers for ${var.domain}"

  security_headers_config {
    dynamic "content_security_policy" {
      for_each = local.content_security_policy != null && !try(local.content_security_policy.report_only, false) ? [local.content_security_policy] : []

      content {
        content_security_policy = content_security_policy.value.policy
        override                = true
      }
    }

    dynamic "strict_transport_security" {
      for_each = local.security_headers.strict_transport_security == null ? [] : [local.security_headers.strict_transport_security]

      content {
        access_control_max_age_sec = strict_transport_security.value.max_age_seconds
        include_subdomains         = strict_transport_security.value.include_subdomains
        preload                    = strict_transport_security.value.preload
        override                   = true
      }
    }

    dynamic "content_type_options" {
      for_each = local.security_headers.content_type_options ? [true] : []

      content {
        override = true
      }
    }

    dynamic "frame_options" {
      for_each = local.security_headers.frame_options == null ? [] : [local.security_headers.frame_options]

      content {
        frame_option = frame_options.value
        override     = true
      }
    }

    dynamic "referrer_policy" {
      for_each = local.security_headers.referrer_policy == null ? [] : [local.security_headers.referrer_policy]

      content {
        referrer_policy = referrer_policy.value
        override        = true
      }
    }
  }

  dynamic "custom_headers_config" {
    for_each = length(local.security_custom_headers) > 0 ? [true] : []

    content {
      dynamic "items" {
        for_each = local.security_custom_headers

        content {
          header   = items.key
          value    = items.value
          override = true
        }
      }
    }
  }
}
