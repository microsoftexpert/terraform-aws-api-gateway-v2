terraform {
 required_version = ">= 1.12.0"

 required_providers {
 aws = {
 source = "hashicorp/aws"
 version = ">= 6.0, < 7.0"
 }
 }
}

###############################################################################
# Region / provider wiring (read before use)
#
# This module does NOT declare a `region` variable (region model) and does
# NOT hard-code a provider. The API, its authorizers, integrations, routes,
# stages, domain names and VPC links are all created with the single inherited
# `aws` provider, so the *caller* decides the Region by choosing which provider
# configuration to pass into the `aws` slot.
#
# Unlike CloudFront/WAFv2(CLOUDFRONT scope)/ACM-for-CloudFront, API Gateway V2 is
# a fully REGIONAL service — including custom domain names. aws_apigatewayv2_
# domain_name.domain_name_configuration.endpoint_type only supports "REGIONAL"
# (the legacy EDGE-optimized option that exists on REST APIs / API Gateway V1 is
# not available on V2). There is NO us-east-1 requirement anywhere in this
# module — wire `certificate_arn` from a REGIONAL tf_mod_aws_acm certificate
# issued in the SAME Region as this module's provider.
#
# module "http_api" {
# source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"
# # inherits the default `aws` provider (whatever Region it points at)
# name = "orders-api"
# protocol_type = "HTTP"
#...
# }
#
# Provider credentials, default_tags and assume_role all live in the caller's
# provider block — never in this module.
###############################################################################
