action "aws_cloudfront_create_invalidation" "app" {
  config {
    distribution_id = aws_cloudfront_distribution.app.id
    paths           = ["/*"]
  }
}

# Only when the module uploads the files. Without dist_root, the deploy invalidates the distribution
resource "terraform_data" "deployment" {
  count = var.dist_root == null ? 0 : 1
  input = local.deployment_hash

  lifecycle {
    action_trigger {
      events  = [before_create, before_update]
      actions = [action.aws_cloudfront_create_invalidation.app]
    }
  }

  depends_on = [aws_s3_object.dist_file]
}

moved {
  from = terraform_data.deployment
  to   = terraform_data.deployment[0]
}
