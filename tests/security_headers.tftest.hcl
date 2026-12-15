# Runs offline against mocked providers: terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_resource "aws_cloudfront_function" {
    defaults = { arn = "arn:aws:cloudfront::123456789012:function/example" }
  }

  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }

  mock_data "aws_route53_zone" {
    defaults = { zone_id = "Z0000000000000" }
  }
}

mock_provider "aws" {
  alias = "east"
}

variables {
  name            = "example"
  domain          = "app.example.com"
  bucket_name     = "app.example.com"
  certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/example"
}

run "no_security_headers" {
  command = apply

  assert {
    condition     = length(aws_cloudfront_response_headers_policy.app) == 0
    error_message = "Without security_headers, no response headers policy is created."
  }

  assert {
    condition     = try(aws_cloudfront_distribution.app.default_cache_behavior[0].response_headers_policy_id, null) == null
    error_message = "Without security_headers, the default cache behavior has no response headers policy."
  }
}

run "report_only_policy" {
  command = apply

  variables {
    security_headers = {
      content_security_policy   = { policy = "default-src 'self'", report_only = true }
      strict_transport_security = {}
      content_type_options      = true
      frame_options             = "DENY"
      referrer_policy           = "strict-origin-when-cross-origin"
    }
  }

  assert {
    condition     = length(aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].content_security_policy) == 0
    error_message = "A report-only policy doesn't set the enforced Content-Security-Policy header."
  }

  assert {
    condition     = one([for item in aws_cloudfront_response_headers_policy.app[0].custom_headers_config[0].items : item.value if item.header == "Content-Security-Policy-Report-Only"]) == "default-src 'self'"
    error_message = "A report-only policy is sent as Content-Security-Policy-Report-Only."
  }

  assert {
    condition     = aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].strict_transport_security[0].access_control_max_age_sec == 31536000
    error_message = "Strict-Transport-Security defaults to a year."
  }

  assert {
    condition     = length(aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].content_type_options) == 1
    error_message = "X-Content-Type-Options is set."
  }

  assert {
    condition     = aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].frame_options[0].frame_option == "DENY"
    error_message = "X-Frame-Options is DENY."
  }

  assert {
    condition     = aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].referrer_policy[0].referrer_policy == "strict-origin-when-cross-origin"
    error_message = "Referrer-Policy is set."
  }

  assert {
    condition     = aws_cloudfront_distribution.app.default_cache_behavior[0].response_headers_policy_id == aws_cloudfront_response_headers_policy.app[0].id
    error_message = "The policy is attached to the default cache behavior."
  }
}

run "enforced_policy" {
  command = apply

  variables {
    security_headers = {
      content_security_policy = { policy = "default-src 'self'" }
    }
  }

  assert {
    condition     = aws_cloudfront_response_headers_policy.app[0].security_headers_config[0].content_security_policy[0].content_security_policy == "default-src 'self'"
    error_message = "An enforced policy sets Content-Security-Policy."
  }

  assert {
    condition     = length(aws_cloudfront_response_headers_policy.app[0].custom_headers_config) == 0
    error_message = "An enforced policy adds no custom headers."
  }
}

run "invalid_frame_options" {
  command = plan

  variables {
    security_headers = { frame_options = "ALLOW" }
  }

  expect_failures = [var.security_headers]
}

run "rejects_headers_that_set_nothing" {
  command = plan

  variables {
    security_headers = {}
  }

  expect_failures = [var.security_headers]
}
