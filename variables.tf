variable "name" {
  type        = string
  nullable    = false
  description = "Name used for the web application's AWS resources"

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "Name must not be empty."
  }
}

variable "domain" {
  type        = string
  nullable    = false
  description = "Application domain name; the first label is removed to derive the Route53 zone"

  validation {
    condition     = can(regex("^[^.]+\\.[^.]+\\.[^.]+(?:\\.[^.]+)*$", var.domain))
    error_message = "Domain must contain at least three DNS labels."
  }
}

variable "dist_root" {
  type        = string
  default     = null
  description = "Root directory recursively searched for the application's index.html, which is uploaded and invalidated on change. Unset, nothing is uploaded and the application's own workflow deploys it"

  validation {
    condition     = var.dist_root == null || try(length(trimspace(var.dist_root)) > 0, false)
    error_message = "Dist root must not be empty."
  }

  validation {
    condition     = var.dist_root == null || try(length(fileset(var.dist_root, "**/index.html")) == 1, false)
    error_message = "Exactly one index.html must exist beneath dist_root."
  }
}

variable "bucket_name" {
  type        = string
  nullable    = false
  description = "Name of the S3 bucket that stores the application files"

  validation {
    condition     = length(trimspace(var.bucket_name)) > 0
    error_message = "Bucket name must not be empty."
  }
}

variable "manage_dns" {
  type        = bool
  default     = true
  nullable    = false
  description = "Look up the Route53 zone and create the application's alias record (default). Set to false when DNS is hosted elsewhere"
}

variable "certificate_arn" {
  type        = string
  default     = null
  description = "ARN of a us-east-1 ACM certificate for the distribution. Default looks up the issued wildcard certificate for the domain's parent"
}

variable "security_headers" {
  type = object({
    content_security_policy = optional(object({
      policy      = string
      report_only = optional(bool, false)
    }))
    strict_transport_security = optional(object({
      max_age_seconds    = optional(number, 31536000)
      include_subdomains = optional(bool, true)
      preload            = optional(bool, false)
    }))
    content_type_options = optional(bool, false)
    frame_options        = optional(string)
    referrer_policy      = optional(string)
    custom_headers       = optional(map(string), {})
  })
  default     = null
  description = "Security headers CloudFront adds to every response, through a response headers policy on the default cache behavior. Unset, no policy is attached"

  validation {
    condition     = try(var.security_headers.content_security_policy, null) == null || try(length(trimspace(var.security_headers.content_security_policy.policy)) > 0, false)
    error_message = "Content security policy must not be empty."
  }

  validation {
    condition = var.security_headers == null || anytrue([
      try(var.security_headers.content_security_policy, null) != null,
      try(var.security_headers.strict_transport_security, null) != null,
      try(var.security_headers.content_type_options, false),
      try(var.security_headers.frame_options, null) != null,
      try(var.security_headers.referrer_policy, null) != null,
      length(try(var.security_headers.custom_headers, {})) > 0,
    ])
    error_message = "Security headers must set at least one header; leave it unset for no policy."
  }

  validation {
    condition     = try(var.security_headers.frame_options, null) == null || contains(["DENY", "SAMEORIGIN"], try(var.security_headers.frame_options, ""))
    error_message = "Frame options must be DENY or SAMEORIGIN."
  }

  validation {
    condition = try(var.security_headers.referrer_policy, null) == null || contains([
      "no-referrer", "no-referrer-when-downgrade", "origin", "origin-when-cross-origin",
      "same-origin", "strict-origin", "strict-origin-when-cross-origin", "unsafe-url",
    ], try(var.security_headers.referrer_policy, ""))
    error_message = "Referrer policy must be one of CloudFront's referrer policy values."
  }
}
