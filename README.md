# terraform-aws-web-app

Deploy a single-page web application to S3 behind CloudFront and Route53.

The distribution serves the bucket's `app/` prefix. The module works in one of
two modes:

- **Terraform uploads the build** (`dist_root` set). The module recursively
  searches `dist_root` for exactly one `index.html`, uploads every file in
  that directory to the bucket under `app/`, and invalidates `/*` after the
  deployed file set changes.
- **The application deploys itself** (`dist_root` unset). The module creates
  the bucket, the distribution, the routing function and the certificate
  setup, but uploads nothing and never invalidates. The application's own
  workflow syncs its build to `s3://<bucket>/app/` and invalidates the
  distribution, using the `bucket` and `distribution_id` outputs (for
  example, with a role from
  [terraform-aws-github-deploy](https://github.com/tfext/terraform-aws-github-deploy)'s
  `static_site` input).

```hcl
module "web_app" {
  source = "github.com/tfext/terraform-aws-web-app"
  # source = "../aws-web-app"

  name        = "example"
  domain      = "app.example.com"
  dist_root   = "${path.root}/../dist" # omit when the application deploys itself
  bucket_name = "app.example.com"

  providers = {
    aws      = aws
    aws.east = aws.east
  }
}
```

The `aws.east` provider must target `us-east-1`, where CloudFront certificates
are stored. The module derives the Route53 zone and wildcard certificate domain
by removing the first label from `domain`.

Pass `certificate_arn` to use a specific `us-east-1` certificate instead of
looking up the issued `*.<parent domain>` certificate, which fails if more than
one matches. Set `manage_dns = false` when the domain's DNS is hosted outside
Route53. No zone is looked up and no record is created, so point a CNAME for
`domain` at the `distribution_domain_name` output yourself.

The bucket uses SSE-S3 (`AES256`) default encryption, and the distribution
requires TLS 1.2 or newer (`TLSv1.2_2021`). The CloudFront function rewrites
extensionless and `.html` requests to `/index.html` for client-side routing.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | required | Name used for the web application's AWS resources |
| `domain` | `string` | required | Application domain name, at least three labels |
| `dist_root` | `string` | `null` | Directory searched recursively for exactly one `index.html`, uploaded under `app/` and invalidated on change. Unset, nothing is uploaded and the application's own workflow deploys it |
| `bucket_name` | `string` | required | Name of the S3 bucket that stores the application files |
| `manage_dns` | `bool` | `true` | Look up the Route53 zone and create the alias record for `domain` |
| `certificate_arn` | `string` | `null` | `us-east-1` ACM certificate ARN. The default looks the certificate up by name |

## Outputs

| Name | Description |
|---|---|
| `distribution_id` | CloudFront distribution ID |
| `distribution_domain_name` | CloudFront domain name, the CNAME target when DNS is hosted elsewhere |
| `distribution_arn` | CloudFront distribution ARN |
| `bucket` | Name of the S3 bucket that stores the application files |
