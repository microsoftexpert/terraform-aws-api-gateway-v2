###############################################################################
# Local derivations
#
# A handful of aws_apigatewayv2_api attributes are only valid for one protocol
# type. They are gated to null for the other type so the provider never
# rejects an argument that does not apply (e.g. cors_configuration on a
# WEBSOCKET API, api_key_selection_expression on an HTTP API).
###############################################################################

locals {
 is_http = var.protocol_type == "HTTP"
 is_websocket = var.protocol_type == "WEBSOCKET"
}

###############################################################################
# API (keystone)
#
# protocol_type is FORCE-NEW (AWS does not support changing it after
# creation). cors_configuration is HTTP-only; api_key_selection_expression is
# WEBSOCKET-only.
###############################################################################

resource "aws_apigatewayv2_api" "this" {
 name = var.name
 protocol_type = var.protocol_type
 description = var.description
 version = var.version_identifier

 route_selection_expression = var.route_selection_expression
 api_key_selection_expression = local.is_websocket ? var.api_key_selection_expression: null
 ip_address_type = var.ip_address_type
 disable_execute_api_endpoint = var.disable_execute_api_endpoint

 dynamic "cors_configuration" {
 for_each = local.is_http && var.cors_configuration != null ? [var.cors_configuration]: []
 content {
 allow_credentials = try(cors_configuration.value.allow_credentials, null)
 allow_headers = try(cors_configuration.value.allow_headers, null)
 allow_methods = try(cors_configuration.value.allow_methods, null)
 allow_origins = try(cors_configuration.value.allow_origins, null)
 expose_headers = try(cors_configuration.value.expose_headers, null)
 max_age = try(cors_configuration.value.max_age, null)
 }
 }

 tags = var.tags
}

###############################################################################
# Authorizers
#
# jwt_configuration is rendered only for JWT authorizers; the remaining
# REQUEST(-only) arguments are simply omitted (null) for JWT authorizers by
# the provider itself, so no additional gating is required there.
###############################################################################

resource "aws_apigatewayv2_authorizer" "this" {
 for_each = var.authorizers

 api_id = aws_apigatewayv2_api.this.id
 name = each.value.name

 authorizer_type = each.value.authorizer_type
 authorizer_uri = try(each.value.authorizer_uri, null)
 authorizer_credentials_arn = try(each.value.authorizer_credentials_arn, null)
 authorizer_payload_format_version = try(each.value.authorizer_payload_format_version, null)
 authorizer_result_ttl_in_seconds = try(each.value.authorizer_result_ttl_in_seconds, null)
 enable_simple_responses = try(each.value.enable_simple_responses, null)
 identity_sources = try(each.value.identity_sources, [])

 dynamic "jwt_configuration" {
 for_each = try(each.value.jwt_configuration, null) != null ? [each.value.jwt_configuration]: []
 content {
 audience = try(jwt_configuration.value.audience, [])
 issuer = jwt_configuration.value.issuer
 }
 }
}

###############################################################################
# Integrations
#
# connection_id resolves vpc_link_key to the VPC Link ID for a private
# HTTP_PROXY integration; it is null (INTERNET) otherwise. tls_config and
# response_parameters are both optional/repeatable blocks.
###############################################################################

resource "aws_apigatewayv2_integration" "this" {
 for_each = var.integrations

 api_id = aws_apigatewayv2_api.this.id

 integration_type = each.value.integration_type
 integration_uri = try(each.value.integration_uri, null)
 integration_method = try(each.value.integration_method, null)
 integration_subtype = try(each.value.integration_subtype, null)

 payload_format_version = try(each.value.payload_format_version, null)

 connection_type = each.value.connection_type
 connection_id = (each.value.connection_type == "VPC_LINK"
 ? aws_apigatewayv2_vpc_link.this[each.value.vpc_link_key].id
: null)

 description = try(each.value.description, null)
 credentials_arn = try(each.value.credentials_arn, null)
 content_handling_strategy = try(each.value.content_handling_strategy, null)
 passthrough_behavior = try(each.value.passthrough_behavior, null)
 request_parameters = try(each.value.request_parameters, {})
 request_templates = try(each.value.request_templates, {})
 template_selection_expression = try(each.value.template_selection_expression, null)
 timeout_milliseconds = try(each.value.timeout_milliseconds, null)

 dynamic "tls_config" {
 for_each = try(each.value.tls_config, null) != null ? [each.value.tls_config]: []
 content {
 server_name_to_verify = try(tls_config.value.server_name_to_verify, null)
 }
 }

 dynamic "response_parameters" {
 for_each = try(each.value.response_parameters, [])
 content {
 status_code = response_parameters.value.status_code
 mappings = response_parameters.value.mappings
 }
 }
}

###############################################################################
# Routes
#
# target is always computed from integration_key (every route in this module
# forwards to a module-managed integration). authorizer_id resolves
# authorizer_key when JWT/CUSTOM authorization is used; it is null for
# NONE/AWS_IAM. The allow_unauthenticated gate lives entirely in variables.tf
# validation — it has no provider-side representation.
###############################################################################

resource "aws_apigatewayv2_route" "this" {
 for_each = var.routes

 api_id = aws_apigatewayv2_api.this.id
 route_key = each.value.route_key
 target = "integrations/${aws_apigatewayv2_integration.this[each.value.integration_key].id}"

 authorization_type = each.value.authorization_type
 authorization_scopes = try(each.value.authorization_scopes, [])
 api_key_required = try(each.value.api_key_required, null)
 operation_name = try(each.value.operation_name, null)

 authorizer_id = (try(each.value.authorizer_key, null) != null
 ? aws_apigatewayv2_authorizer.this[each.value.authorizer_key].id
: null)
}

###############################################################################
# Route responses / integration responses (WebSocket two-way messaging)
###############################################################################

resource "aws_apigatewayv2_route_response" "this" {
 for_each = var.route_responses

 api_id = aws_apigatewayv2_api.this.id
 route_id = aws_apigatewayv2_route.this[each.value.route_key].id
 route_response_key = each.value.route_response_key
 model_selection_expression = try(each.value.model_selection_expression, null)
 response_models = try(each.value.response_models, {})
}

resource "aws_apigatewayv2_integration_response" "this" {
 for_each = var.integration_responses

 api_id = aws_apigatewayv2_api.this.id
 integration_id = aws_apigatewayv2_integration.this[each.value.integration_key].id
 integration_response_key = each.value.integration_response_key
 content_handling_strategy = try(each.value.content_handling_strategy, null)
 response_templates = try(each.value.response_templates, {})
 template_selection_expression = try(each.value.template_selection_expression, null)
}

###############################################################################
# Models
###############################################################################

resource "aws_apigatewayv2_model" "this" {
 for_each = var.models

 api_id = aws_apigatewayv2_api.this.id
 name = each.value.name
 content_type = each.value.content_type
 schema = each.value.schema
 description = try(each.value.description, null)
}

###############################################################################
# Deployments
#
# Only needed for stages with auto_deploy = false (WebSocket APIs, or an HTTP
# stage opting into manual promotion). create_before_destroy avoids a gap
# where the stage would otherwise point at a deleted deployment_id mid-apply.
###############################################################################

resource "aws_apigatewayv2_deployment" "this" {
 for_each = var.deployments

 api_id = aws_apigatewayv2_api.this.id
 description = try(each.value.description, null)
 triggers = try(each.value.triggers, {})

 lifecycle {
 create_before_destroy = true
 }

 depends_on = [aws_apigatewayv2_route.this, aws_apigatewayv2_integration.this]
}

###############################################################################
# Stages
#
# access_log_settings is rendered unconditionally — access_log_destination_arn
# is a required (non-null) field in variables.tf, so every stage is
# access-logged from the first apply (secure baseline).
###############################################################################

resource "aws_apigatewayv2_stage" "this" {
 for_each = var.stages

 api_id = aws_apigatewayv2_api.this.id
 name = each.value.name

 auto_deploy = each.value.auto_deploy
 deployment_id = (try(each.value.deployment_key, null) != null
 ? aws_apigatewayv2_deployment.this[each.value.deployment_key].id
: null)

 description = try(each.value.description, null)
 client_certificate_id = try(each.value.client_certificate_id, null)
 stage_variables = try(each.value.stage_variables, {})

 access_log_settings {
 destination_arn = each.value.access_log_destination_arn
 format = each.value.access_log_format
 }

 default_route_settings {
 data_trace_enabled = try(each.value.default_route_settings.data_trace_enabled, false)
 detailed_metrics_enabled = try(each.value.default_route_settings.detailed_metrics_enabled, false)
 logging_level = try(each.value.default_route_settings.logging_level, "OFF")
 throttling_burst_limit = try(each.value.default_route_settings.throttling_burst_limit, null)
 throttling_rate_limit = try(each.value.default_route_settings.throttling_rate_limit, null)
 }

 dynamic "route_settings" {
 for_each = each.value.route_settings
 content {
 route_key = var.routes[route_settings.key].route_key
 data_trace_enabled = try(route_settings.value.data_trace_enabled, false)
 detailed_metrics_enabled = try(route_settings.value.detailed_metrics_enabled, false)
 logging_level = try(route_settings.value.logging_level, "OFF")
 throttling_burst_limit = try(route_settings.value.throttling_burst_limit, null)
 throttling_rate_limit = try(route_settings.value.throttling_rate_limit, null)
 }
 }

 tags = merge(var.tags, try(each.value.tags, {}))
}

###############################################################################
# Custom domain names
#
# endpoint_type is hard-coded to "REGIONAL" — it is the only value the
# provider accepts for API Gateway V2 (no EDGE-optimized option, unlike
# REST APIs / API Gateway V1). security_policy defaults to TLS_1_2 in
# variables.tf (the only value the provider accepts today).
###############################################################################

resource "aws_apigatewayv2_domain_name" "this" {
 for_each = var.domain_names

 domain_name = each.value.domain_name

 domain_name_configuration {
 certificate_arn = each.value.certificate_arn
 endpoint_type = "REGIONAL"
 security_policy = each.value.security_policy
 ip_address_type = each.value.ip_address_type
 ownership_verification_certificate_arn = try(each.value.ownership_verification_certificate_arn, null)
 }

 dynamic "mutual_tls_authentication" {
 for_each = try(each.value.mutual_tls_authentication, null) != null ? [each.value.mutual_tls_authentication]: []
 content {
 truststore_uri = mutual_tls_authentication.value.truststore_uri
 truststore_version = try(mutual_tls_authentication.value.truststore_version, null)
 }
 }

 tags = merge(var.tags, try(each.value.tags, {}))

 dynamic "timeouts" {
 for_each = (var.timeouts.create != null || var.timeouts.update != null) ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 update = try(timeouts.value.update, null)
 }
 }
}

###############################################################################
# API mappings — bind a stage of THIS API to a custom domain name
###############################################################################

resource "aws_apigatewayv2_api_mapping" "this" {
 for_each = var.api_mappings

 api_id = aws_apigatewayv2_api.this.id
 domain_name = aws_apigatewayv2_domain_name.this[each.value.domain_name_key].id
 stage = aws_apigatewayv2_stage.this[each.value.stage_key].id
 api_mapping_key = try(each.value.api_mapping_key, null)
}

###############################################################################
# Routing rules — migrate a custom domain name from a v1 REST API to this
# HTTP API incrementally, by header/path condition.
###############################################################################

resource "aws_apigatewayv2_routing_rule" "this" {
 for_each = var.routing_rules

 domain_name = aws_apigatewayv2_domain_name.this[each.value.domain_name_key].domain_name
 priority = try(each.value.priority, null)

 condition {
 dynamic "match_base_paths" {
 for_each = length(try(each.value.match_base_paths, [])) > 0 ? [each.value.match_base_paths]: []
 content {
 any_of = match_base_paths.value
 }
 }

 dynamic "match_headers" {
 for_each = length(try(each.value.match_headers, [])) > 0 ? [each.value.match_headers]: []
 content {
 dynamic "any_of" {
 for_each = match_headers.value
 content {
 header = any_of.value.header
 value_glob = any_of.value.value_glob
 }
 }
 }
 }
 }

 action {
 invoke_api {
 api_id = each.value.target_api_id
 stage = each.value.target_stage
 strip_base_path = each.value.strip_base_path
 }
 }
}

###############################################################################
# VPC Links — private HTTP_PROXY integrations into a VPC
###############################################################################

resource "aws_apigatewayv2_vpc_link" "this" {
 for_each = var.vpc_links

 name = each.value.name
 security_group_ids = each.value.security_group_ids
 subnet_ids = each.value.subnet_ids

 tags = merge(var.tags, try(each.value.tags, {}))
}
