###############################################################################
# Primary outputs (id + arn)
###############################################################################

output "id" {
 description = "The API identifier."
 value = aws_apigatewayv2_api.this.id
}

output "arn" {
 description = <<EOT
ARN of the API (cross-resource reference type:
arn:aws:apigateway:<region>::/apis/<api-id>). Consumed by IAM policies granting
management access to this specific API.
EOT
 value = aws_apigatewayv2_api.this.arn
}

output "name" {
 description = "The name of the API."
 value = aws_apigatewayv2_api.this.name
}

###############################################################################
# Invocation
###############################################################################

output "api_endpoint" {
 description = <<EOT
Default execute-api endpoint URI: https://{api_id}.execute-api.{region}.amazonaws.com
for HTTP APIs, or wss://{api_id}.execute-api.{region}.amazonaws.com for
WebSocket APIs. Reachable unless disable_execute_api_endpoint = true.
EOT
 value = aws_apigatewayv2_api.this.api_endpoint
}

output "execution_arn" {
 description = <<EOT
ARN prefix for use in an aws_lambda_permission source_arn (Lambda integrations
must grant apigateway.amazonaws.com invoke permission scoped to this ARN — that
permission is granted by the CALLER, typically alongside terraform-aws-lambda,
not by this module) or in an IAM policy authorizing the WebSocket @connections
API.
EOT
 value = aws_apigatewayv2_api.this.execution_arn
}

output "invoke_urls" {
 description = "Map of stage key => full invoke URL for that stage (api_endpoint + stage path)."
 value = { for k, s in aws_apigatewayv2_stage.this: k => s.invoke_url }
}

###############################################################################
# Authorizers / integrations / routes
###############################################################################

output "authorizer_ids" {
 description = "Map of authorizer key => authorizer ID. Referenced by routes[*].authorizer_key at plan time; surfaced for external reference."
 value = { for k, a in aws_apigatewayv2_authorizer.this: k => a.id }
}

output "integration_ids" {
 description = "Map of integration key => integration ID."
 value = { for k, i in aws_apigatewayv2_integration.this: k => i.id }
}

output "route_ids" {
 description = "Map of route key => route ID."
 value = { for k, r in aws_apigatewayv2_route.this: k => r.id }
}

###############################################################################
# Stages
###############################################################################

output "stage_ids" {
 description = "Map of stage key => stage ID (the stage name)."
 value = { for k, s in aws_apigatewayv2_stage.this: k => s.id }
}

output "stage_arns" {
 description = "Map of stage key => stage ARN."
 value = { for k, s in aws_apigatewayv2_stage.this: k => s.arn }
}

output "stage_execution_arns" {
 description = "Map of stage key => execution ARN, for aws_lambda_permission source_arn scoped to a specific stage."
 value = { for k, s in aws_apigatewayv2_stage.this: k => s.execution_arn }
}

###############################################################################
# Custom domain names
###############################################################################

output "domain_name_ids" {
 description = "Map of domain_names key => domain name identifier (the domain name string itself)."
 value = { for k, d in aws_apigatewayv2_domain_name.this: k => d.id }
}

output "domain_name_arns" {
 description = "Map of domain_names key => domain name ARN."
 value = { for k, d in aws_apigatewayv2_domain_name.this: k => d.arn }
}

output "domain_name_target_domain_names" {
 description = "Map of domain_names key => target_domain_name, for a Route 53 alias record's `name`."
 value = { for k, d in aws_apigatewayv2_domain_name.this: k => d.domain_name_configuration[0].target_domain_name }
}

output "domain_name_hosted_zone_ids" {
 description = "Map of domain_names key => hosted_zone_id, for a Route 53 alias record's `zone_id`. Wire into terraform-aws-route53-zone."
 value = { for k, d in aws_apigatewayv2_domain_name.this: k => d.domain_name_configuration[0].hosted_zone_id }
}

###############################################################################
# VPC Links
###############################################################################

output "vpc_link_ids" {
 description = "Map of vpc_links key => VPC Link ID. Referenced by integrations[*].vpc_link_key at plan time."
 value = { for k, v in aws_apigatewayv2_vpc_link.this: k => v.id }
}

output "vpc_link_arns" {
 description = "Map of vpc_links key => VPC Link ARN."
 value = { for k, v in aws_apigatewayv2_vpc_link.this: k => v.arn }
}

###############################################################################
# Tags
###############################################################################

output "tags_all" {
 description = "All tags on the API, including those inherited from provider default_tags (resource tags win on key conflict)."
 value = aws_apigatewayv2_api.this.tags_all
}
