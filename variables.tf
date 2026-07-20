###############################################################################
# Identity
###############################################################################

variable "name" {
 description = <<EOT
Name of the API Gateway V2 API. Max 128 characters. Not FORCE-NEW — the
underlying aws_apigatewayv2_api.name can be updated in place.
EOT
 type = string

 validation {
 condition = length(var.name) > 0 && length(var.name) <= 128
 error_message = "name must be between 1 and 128 characters."
 }
}

variable "protocol_type" {
 description = <<EOT
API protocol. FORCE-NEW — AWS does not support changing an API's protocol type
after creation; any change replaces the API (and every child route/integration/
stage attached to it). One of:
 - "HTTP" — HTTP API. Modern, cheaper, lower-latency replacement for most
 REST API (v1) proxy use cases. Supports JWT authorizers, CORS.
 - "WEBSOCKET" — WebSocket API. Persistent, bidirectional connections; unique
 to API Gateway V2 (no v1 equivalent). Supports route_key-based
 message routing ($connect, $disconnect, $default, custom).
EOT
 type = string

 validation {
 condition = contains(["HTTP", "WEBSOCKET"], var.protocol_type)
 error_message = "protocol_type must be one of: HTTP, WEBSOCKET."
 }
}

###############################################################################
# Core API configuration
###############################################################################

variable "description" {
 description = "Description of the API. Max 1024 characters."
 type = string
 default = null
}

variable "version_identifier" {
 description = "Version identifier for the API (arbitrary caller-defined string, not a schema version). Max 64 characters."
 type = string
 default = null
}

variable "cors_configuration" {
 description = <<EOT
Cross-origin resource sharing (CORS) configuration. HTTP APIs only (ignored /
not applicable for WEBSOCKET). Null (default) disables CORS handling by API
Gateway entirely (the backend integration must handle CORS itself).

 - allow_credentials: whether credentials are included in the CORS request.
 - allow_headers: set of allowed HTTP headers.
 - allow_methods: set of allowed HTTP methods.
 - allow_origins: set of allowed origins. SECURE DEFAULT GUIDANCE: never
 set this to ["*"] for an API that also sets
 allow_credentials = true (browsers reject the
 combination, and it is a broad CORS posture for an
 PII-adjacent API regardless).
 - expose_headers: set of HTTP headers exposed to the browser.
 - max_age: seconds the browser may cache a preflight response.
EOT
 type = object({
 allow_credentials = optional(bool)
 allow_headers = optional(list(string))
 allow_methods = optional(list(string))
 allow_origins = optional(list(string))
 expose_headers = optional(list(string))
 max_age = optional(number)
 })
 default = null
}

variable "route_selection_expression" {
 description = <<EOT
Route selection expression for the API. Defaults to "$request.method
$request.path" (the AWS default, applicable to HTTP APIs). For WEBSOCKET APIs,
callers virtually always set this to "$request.body.action" so routes are
selected on a JSON field in the message body instead.
EOT
 type = string
 default = "$request.method $request.path"
}

variable "api_key_selection_expression" {
 description = <<EOT
API key selection expression. WEBSOCKET APIs only. One of
"$context.authorizer.usageIdentifierKey" or "$request.header.x-api-key".
Defaults to "$request.header.x-api-key" (the AWS default).
EOT
 type = string
 default = "$request.header.x-api-key"

 validation {
 condition = contains(["$context.authorizer.usageIdentifierKey", "$request.header.x-api-key"], var.api_key_selection_expression)
 error_message = "api_key_selection_expression must be one of: $context.authorizer.usageIdentifierKey, $request.header.x-api-key."
 }
}

variable "ip_address_type" {
 description = <<EOT
IP address types that can invoke the API. "ipv4" (default) allows only IPv4;
"dualstack" allows both IPv4 and IPv6.
EOT
 type = string
 default = "ipv4"

 validation {
 condition = contains(["ipv4", "dualstack"], var.ip_address_type)
 error_message = "ip_address_type must be one of: ipv4, dualstack."
 }
}

variable "disable_execute_api_endpoint" {
 description = <<EOT
Whether the default execute-api endpoint ({api_id}.execute-api.{region}.
amazonaws.com) is disabled. Defaults to false (AWS default — the default
endpoint is reachable). Set true once a custom domain_names entry is live and
you want to require clients to use it exclusively (recommended hardening for
production APIs fronted by a custom domain).
EOT
 type = bool
 default = false
}

###############################################################################
# Authorizers (child collection — for_each over map(object))
###############################################################################

variable "authorizers" {
 description = <<EOT
Map of authorizers keyed by a stable name, each rendered as one
aws_apigatewayv2_authorizer. Referenced by routes[*].authorizer_key.

 - name: authorizer name (max 128 chars).
 - authorizer_type: "JWT" (HTTP APIs only — validates a
 bearer JWT, e.g. from Cognito or an
 OIDC IdP) or "REQUEST" (invokes a
 Lambda authorizer with request context).
 - jwt_configuration: REQUIRED when authorizer_type = "JWT".
 - audience: list of accepted JWT audiences (aud claim).
 - issuer: base URL of the token issuer, e.g. a Cognito user pool
 endpoint (terraform-aws-cognito) or external OIDC issuer.
 - authorizer_uri: Lambda invoke_arn. REQUIRED when
 authorizer_type = "REQUEST". Wire from
 terraform-aws-lambda's invoke_arn output.
 - authorizer_credentials_arn: IAM role ARN API Gateway assumes to
 invoke a REQUEST authorizer, if the
 Lambda's resource policy does not
 already grant apigateway.amazonaws.com.
 - authorizer_payload_format_version: "1.0" or "2.0". Required for HTTP API
 REQUEST (Lambda) authorizers.
 - authorizer_result_ttl_in_seconds: cache TTL for authorizer responses,
 0-3600. Defaults to 300. HTTP APIs only.
 - enable_simple_responses: whether a Lambda authorizer may return a
 simple boolean instead of an IAM policy.
 HTTP APIs only. Defaults to false.
 - identity_sources: request locations carrying the identity
 (e.g. ["$request.header.Authorization"]
 for JWT, or a custom header/query string
 for REQUEST). Defaults to [].
EOT
 type = map(object({
 name = string
 authorizer_type = string
 jwt_configuration = optional(object({
 audience = optional(list(string), [])
 issuer = string
 }))
 authorizer_uri = optional(string)
 authorizer_credentials_arn = optional(string)
 authorizer_payload_format_version = optional(string)
 authorizer_result_ttl_in_seconds = optional(number, 300)
 enable_simple_responses = optional(bool, false)
 identity_sources = optional(list(string), [])
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.authorizers: contains(["JWT", "REQUEST"], v.authorizer_type)])
 error_message = "Each authorizers[*].authorizer_type must be one of: JWT, REQUEST."
 }

 validation {
 condition = alltrue([for k, v in var.authorizers: v.authorizer_type != "JWT" || v.jwt_configuration != null])
 error_message = "Each authorizers[*] with authorizer_type = JWT must set jwt_configuration."
 }

 validation {
 condition = alltrue([for k, v in var.authorizers: v.authorizer_type != "REQUEST" || v.authorizer_uri != null])
 error_message = "Each authorizers[*] with authorizer_type = REQUEST must set authorizer_uri (the Lambda invoke_arn)."
 }
}

###############################################################################
# Integrations (child collection — for_each over map(object))
###############################################################################

variable "integrations" {
 description = <<EOT
Map of backend integrations keyed by a stable name, each rendered as one
aws_apigatewayv2_integration. Referenced by routes[*].integration_key.

 - integration_type: "AWS_PROXY" (Lambda proxy — the common case), "HTTP_PROXY"
 (proxy to an HTTP(S) backend, including a private ALB/NLB
 listener via vpc_link_key), "MOCK" (WebSocket only),
 "AWS" (WebSocket only, non-proxy AWS service integration),
 "HTTP" (WebSocket only, non-proxy HTTP integration).
 - integration_uri: Lambda invoke_arn (AWS_PROXY), fully-qualified backend
 URL (HTTP_PROXY internet), or the ALB/NLB listener ARN /
 Cloud Map service ARN (HTTP_PROXY private, with
 vpc_link_key set).
 - integration_method: backend HTTP method. Defaults to "POST" (the common
 Lambda-proxy invocation method). Use "ANY" for HTTP_PROXY.
 - integration_subtype: AWS service action for a native AWS_PROXY service
 integration on HTTP APIs (e.g. "SQS-SendMessage").
 Mutually exclusive in practice with integration_uri.
 - payload_format_version: "1.0" or "2.0". Defaults to "2.0" (the modern Lambda
 proxy event/response shape; use "1.0" only for
 compatibility with REST-API-style Lambda handlers).
 - connection_type: "INTERNET" (default) or "VPC_LINK" for a private
 integration into a VPC.
 - vpc_link_key: key into var.vpc_links. REQUIRED when connection_type
 = "VPC_LINK". Resolved to the VPC Link ID and passed as
 connection_id.
 - description: integration description.
 - credentials_arn: IAM role ARN API Gateway assumes to invoke the backend
 (e.g. required for AWS_PROXY service integrations,
 or an HTTP_PROXY private integration whose backend
 requires SigV4).
 - content_handling_strategy: "CONVERT_TO_BINARY" / "CONVERT_TO_TEXT". WebSocket only.
 - passthrough_behavior: "WHEN_NO_MATCH" (default) / "WHEN_NO_TEMPLATES" / "NEVER". WebSocket only.
 - request_parameters: map of parameter mappings (WebSocket) or HTTP API
 parameter transformations / AWS_PROXY subtype parameters.
 - request_templates: map of Velocity templates. WebSocket only.
 - template_selection_expression: selects a request_templates entry. WebSocket only.
 - timeout_milliseconds: backend timeout. 50-29000 (WebSocket) / 50-30000 (HTTP).
 Null leaves the AWS default (29s / 30s respectively).
 - tls_config: { server_name_to_verify } for a private HTTP_PROXY
 integration's TLS handshake / SNI. HTTP APIs only.
 - response_parameters: list of { status_code (200-599), mappings (map(string)) }
 response transformation blocks. HTTP APIs only.
EOT
 type = map(object({
 integration_type = string
 integration_uri = optional(string)
 integration_method = optional(string, "POST")
 integration_subtype = optional(string)
 payload_format_version = optional(string, "2.0")
 connection_type = optional(string, "INTERNET")
 vpc_link_key = optional(string)
 description = optional(string)
 credentials_arn = optional(string)
 content_handling_strategy = optional(string)
 passthrough_behavior = optional(string, "WHEN_NO_MATCH")
 request_parameters = optional(map(string), {})
 request_templates = optional(map(string), {})
 template_selection_expression = optional(string)
 timeout_milliseconds = optional(number)
 tls_config = optional(object({
 server_name_to_verify = optional(string)
 }))
 response_parameters = optional(list(object({
 status_code = number
 mappings = map(string)
 })), [])
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.integrations: contains(["AWS", "AWS_PROXY", "HTTP", "HTTP_PROXY", "MOCK"], v.integration_type)])
 error_message = "Each integrations[*].integration_type must be one of: AWS, AWS_PROXY, HTTP, HTTP_PROXY, MOCK."
 }

 validation {
 condition = alltrue([for k, v in var.integrations: contains(["INTERNET", "VPC_LINK"], v.connection_type)])
 error_message = "Each integrations[*].connection_type must be one of: INTERNET, VPC_LINK."
 }

 validation {
 condition = alltrue([for k, v in var.integrations: v.connection_type != "VPC_LINK" || v.vpc_link_key != null])
 error_message = "Each integrations[*] with connection_type = VPC_LINK must set vpc_link_key."
 }
}

###############################################################################
# Routes (child collection — for_each over map(object))
###############################################################################

variable "routes" {
 description = <<EOT
Map of routes keyed by a stable name, each rendered as one aws_apigatewayv2_route.
Referenced by route_responses[*].route_key and stages[*].route_settings keys.

 - route_key: "$default", or "METHOD /path" for HTTP APIs (e.g.
 "GET /pets"); "$connect" / "$disconnect" / "$default"
 or a custom action string for WebSocket APIs.
 - integration_key: key into var.integrations — the backend this route
 forwards to (rendered as target =
 "integrations/<id>").
 - authorization_type: "NONE" (default), "JWT", "AWS_IAM", or "CUSTOM".
 WebSocket APIs do not support "JWT".
 - authorizer_key: key into var.authorizers. Required when
 authorization_type is "JWT" or "CUSTOM".
 - authorization_scopes: OAuth scopes required alongside a JWT authorizer.
 - api_key_required: whether an API key is required. WebSocket only.
 Defaults to false.
 - operation_name: friendly operation name for the route.
 - allow_unauthenticated: SECURE-BY-DEFAULT GATE. Must be explicitly set true
 to leave a route at authorization_type = "NONE".
 This is a module-only flag (not a provider
 argument) that forces every route to make an
 affirmative, reviewable choice about being public
 versus requiring JWT/AWS_IAM/CUSTOM authorization.
EOT
 type = map(object({
 route_key = string
 integration_key = string
 authorization_type = optional(string, "NONE")
 authorizer_key = optional(string)
 authorization_scopes = optional(list(string), [])
 api_key_required = optional(bool, false)
 operation_name = optional(string)
 allow_unauthenticated = optional(bool, false)
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.routes: contains(["NONE", "JWT", "AWS_IAM", "CUSTOM"], v.authorization_type)])
 error_message = "Each routes[*].authorization_type must be one of: NONE, JWT, AWS_IAM, CUSTOM."
 }

 validation {
 condition = alltrue([for k, v in var.routes: v.authorization_type != "NONE" || v.allow_unauthenticated == true])
 error_message = "Each routes[*] with authorization_type = NONE must set allow_unauthenticated = true (documented, explicit opt-out of the secure-by-default posture requiring authorization on every route)."
 }

 validation {
 condition = alltrue([for k, v in var.routes: !contains(["JWT", "CUSTOM"], v.authorization_type) || v.authorizer_key != null])
 error_message = "Each routes[*] with authorization_type JWT or CUSTOM must set authorizer_key."
 }
}

###############################################################################
# Route responses / integration responses (WebSocket two-way messaging)
###############################################################################

variable "route_responses" {
 description = <<EOT
Map of route responses keyed by a stable name, each rendered as one
aws_apigatewayv2_route_response. WebSocket APIs only — required for two-way
(request/response) routes; only route_response_key = "$default" is supported.

 - route_key: key into var.routes.
 - route_response_key: must be "$default".
 - model_selection_expression: selects a response_models entry.
 - response_models: map of content-type => model name.
EOT
 type = map(object({
 route_key = string
 route_response_key = string
 model_selection_expression = optional(string)
 response_models = optional(map(string), {})
 }))
 default = {}
}

variable "integration_responses" {
 description = <<EOT
Map of integration responses keyed by a stable name, each rendered as one
aws_apigatewayv2_integration_response. WebSocket APIs only.

 - integration_key: key into var.integrations.
 - integration_response_key: response selection key, e.g. "/200/".
 - content_handling_strategy: "CONVERT_TO_BINARY" / "CONVERT_TO_TEXT".
 - response_templates: map of Velocity templates.
 - template_selection_expression: selects a response_templates entry.
EOT
 type = map(object({
 integration_key = string
 integration_response_key = string
 content_handling_strategy = optional(string)
 response_templates = optional(map(string), {})
 template_selection_expression = optional(string)
 }))
 default = {}
}

###############################################################################
# Models
###############################################################################

variable "models" {
 description = <<EOT
Map of request/response models keyed by a stable name, each rendered as one
aws_apigatewayv2_model.

 - name: model name (alphanumeric only). Max 128 characters.
 - schema: JSON Schema (draft 4) document, as a jsonencode()'d string.
 Max 32768 characters.
 - content_type: content type the model applies to. Defaults to
 "application/json".
 - description: model description.
EOT
 type = map(object({
 name = string
 schema = string
 content_type = optional(string, "application/json")
 description = optional(string)
 }))
 default = {}
}

###############################################################################
# Deployments (WebSocket APIs / auto_deploy = false HTTP stages)
###############################################################################

variable "deployments" {
 description = <<EOT
Map of deployments keyed by a stable name, each rendered as one
aws_apigatewayv2_deployment. Only needed when a stage's auto_deploy = false
(the HTTP API default posture in this module is auto_deploy = true, which
manages deployment automatically — WebSocket APIs and any HTTP stage that
opts into manual promotion need an explicit deployment). Referenced by
stages[*].deployment_key.

 - description: deployment description.
 - triggers: map of arbitrary keys/values that, when changed, force a new
 deployment (e.g. a hash of the routes/integrations that feed
 it). The module always applies
 lifecycle { create_before_destroy = true } to deployments.
EOT
 type = map(object({
 description = optional(string)
 triggers = optional(map(string), {})
 }))
 default = {}
}

###############################################################################
# Stages (child collection — for_each over map(object))
###############################################################################

variable "stages" {
 description = <<EOT
Map of stages keyed by a stable name, each rendered as one aws_apigatewayv2_stage.
Referenced by api_mappings[*].stage_key.

SECURE DEFAULT: access_log_settings is ALWAYS rendered — access_log_destination_arn
is a REQUIRED field (no empty-string default), so every stage ships with access
logging on from the first apply. Wire access_log_destination_arn from
terraform-aws-cloudwatch-log-group's arn output.

 - name: stage name (e.g. "prod", "$default" for HTTP
 APIs to serve at the API root with no stage
 path segment).
 - auto_deploy: whether route/integration changes deploy
 automatically. Defaults to true (HTTP APIs).
 Set false and wire deployment_key for manual
 promotion or for WebSocket APIs.
 - deployment_key: key into var.deployments. Required when
 auto_deploy = false.
 - description: stage description.
 - client_certificate_id: mTLS client certificate ID for backend calls.
 WebSocket APIs only.
 - access_log_destination_arn: REQUIRED. CloudWatch Logs log group ARN to
 receive access logs (trailing ":*" is trimmed
 by the provider). Wire from
 terraform-aws-cloudwatch-log-group.
 - access_log_format: single-line access log format string.
 Defaults to a JSON line covering requestId,
 sourceIp, requestTime, routeKey, status,
 protocol and responseLength.
 - default_route_settings: throttle/logging defaults applied to every
 route unless overridden in route_settings.
 - data_trace_enabled: WebSocket only. Defaults to false.
 - detailed_metrics_enabled: Defaults to false.
 - logging_level: "ERROR" | "INFO" | "OFF". WebSocket only.
 Defaults to "OFF".
 - throttling_burst_limit: requests.
 - throttling_rate_limit: requests/second.
 - route_settings: map keyed by the SAME key used in var.routes,
 overriding default_route_settings per route.
 - stage_variables: map of stage variables exposed to
 integrations as $stageVariables.
 - tags: extra tags merged over module tags for this
 stage.
EOT
 type = map(object({
 name = string
 auto_deploy = optional(bool, true)
 deployment_key = optional(string)
 description = optional(string)
 client_certificate_id = optional(string)
 access_log_destination_arn = string
 access_log_format = optional(string, "{\"requestId\":\"$context.requestId\",\"ip\":\"$context.identity.sourceIp\",\"requestTime\":\"$context.requestTime\",\"routeKey\":\"$context.routeKey\",\"status\":\"$context.status\",\"protocol\":\"$context.protocol\",\"responseLength\":\"$context.responseLength\",\"integrationError\":\"$context.integrationErrorMessage\"}")
 default_route_settings = optional(object({
 data_trace_enabled = optional(bool, false)
 detailed_metrics_enabled = optional(bool, false)
 logging_level = optional(string, "OFF")
 throttling_burst_limit = optional(number)
 throttling_rate_limit = optional(number)
 }), {})
 route_settings = optional(map(object({
 data_trace_enabled = optional(bool, false)
 detailed_metrics_enabled = optional(bool, false)
 logging_level = optional(string, "OFF")
 throttling_burst_limit = optional(number)
 throttling_rate_limit = optional(number)
 })), {})
 stage_variables = optional(map(string), {})
 tags = optional(map(string), {})
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.stages: length(trimspace(v.access_log_destination_arn)) > 0])
 error_message = "Each stages[*].access_log_destination_arn is required and must be non-empty (secure baseline — every stage is access-logged). Wire from terraform-aws-cloudwatch-log-group."
 }

 validation {
 condition = alltrue([for k, v in var.stages: v.auto_deploy == true || v.deployment_key != null])
 error_message = "Each stages[*] with auto_deploy = false must set deployment_key (a matching entry in var.deployments)."
 }
}

###############################################################################
# Custom domain names (child collection — for_each over map(object))
###############################################################################

variable "domain_names" {
 description = <<EOT
Map of custom domain names keyed by a stable name, each rendered as one
aws_apigatewayv2_domain_name. Referenced by api_mappings[*].domain_name_key and
routing_rules[*].domain_name_key.

 - domain_name: FQDN (e.g. "api.example.com"). Max 512 characters.
 - certificate_arn: REGIONAL ACM certificate ARN (same Region as this
 module — API Gateway V2 custom domains only support
 endpoint_type = "REGIONAL", unlike CloudFront). Wire
 from terraform-aws-acm.
 - security_policy: TLS security policy. Only "TLS_1_2" is a valid value
 today; defaults to "TLS_1_2" (also the floor).
 - ip_address_type: "ipv4" (default) or "dualstack".
 - ownership_verification_certificate_arn: ACM-issued ownership-verification
 certificate ARN, required only when certificate_arn was
 issued by an ACM Private CA or mutual_tls_authentication
 uses an ACM-imported certificate.
 - mutual_tls_authentication: optional mTLS config.
 - truststore_uri: s3://bucket/key pointing at the PEM truststore.
 - truststore_version: S3 object version (requires bucket versioning).
 - tags: extra tags merged over module tags for this domain.
EOT
 type = map(object({
 domain_name = string
 certificate_arn = string
 security_policy = optional(string, "TLS_1_2")
 ip_address_type = optional(string, "ipv4")
 ownership_verification_certificate_arn = optional(string)
 mutual_tls_authentication = optional(object({
 truststore_uri = string
 truststore_version = optional(string)
 }))
 tags = optional(map(string), {})
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.domain_names: v.security_policy == "TLS_1_2"])
 error_message = "Each domain_names[*].security_policy must be TLS_1_2 (the only value the provider currently accepts, and the TLS floor)."
 }

 validation {
 condition = alltrue([for k, v in var.domain_names: contains(["ipv4", "dualstack"], v.ip_address_type)])
 error_message = "Each domain_names[*].ip_address_type must be one of: ipv4, dualstack."
 }
}

###############################################################################
# API mappings (child collection — for_each over map(object))
###############################################################################

variable "api_mappings" {
 description = <<EOT
Map of API mappings keyed by a stable name, each rendered as one
aws_apigatewayv2_api_mapping — binds a stage of THIS API to a custom domain
name at an optional path.

 - domain_name_key: key into var.domain_names.
 - stage_key: key into var.stages.
 - api_mapping_key: optional URL path segment (e.g. "v1"). Omit to map the
 stage at the domain root.
EOT
 type = map(object({
 domain_name_key = string
 stage_key = string
 api_mapping_key = optional(string)
 }))
 default = {}
}

###############################################################################
# Routing rules (child collection — for_each over map(object))
###############################################################################

variable "routing_rules" {
 description = <<EOT
Map of routing rules keyed by a stable name, each rendered as one
aws_apigatewayv2_routing_rule. Routes traffic arriving at a custom domain name
to a target REST API (API Gateway V1) stage based on header/path conditions —
the mechanism AWS provides for incrementally migrating a v1 REST API to HTTP
APIs behind one custom domain (domain_names[*].routing_mode must be
"ROUTING_RULE_ONLY" or "ROUTING_RULE_THEN_API_MAPPING" for rules to take
effect; this module does not set routing_mode, so add it via a domain_names
override if using this feature).

 - domain_name_key: key into var.domain_names.
 - priority: 1-1,000,000, lower evaluated first. Must be unique
 per domain name.
 - match_base_paths: list of case-sensitive base paths to match (any_of).
 - match_headers: list of { header, value_glob } header matchers (any_of).
 - target_api_id: REST (v1) API identifier to invoke. Out-of-scope
 reference — wire from terraform-aws-api-gateway.
 - target_stage: REST (v1) API stage name to invoke.
 - strip_base_path: whether the matched base path is stripped before
 forwarding. Defaults to true.
EOT
 type = map(object({
 domain_name_key = string
 priority = optional(number)
 match_base_paths = optional(list(string), [])
 match_headers = optional(list(object({
 header = string
 value_glob = string
 })), [])
 target_api_id = string
 target_stage = string
 strip_base_path = optional(bool, true)
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.routing_rules: v.priority == null || (v.priority >= 1 && v.priority <= 1000000)])
 error_message = "Each routing_rules[*].priority must be between 1 and 1000000."
 }
}

###############################################################################
# VPC Links (child collection — for_each over map(object))
###############################################################################

variable "vpc_links" {
 description = <<EOT
Map of VPC Links keyed by a stable name, each rendered as one
aws_apigatewayv2_vpc_link — enables a private HTTP_PROXY integration from an
HTTP API into resources inside a VPC (an internal ALB/NLB listener or Cloud Map
service). Referenced by integrations[*].vpc_link_key.

 - name: VPC Link name. Max 128 characters.
 - security_group_ids: security groups attached to the VPC Link's ENIs. Wire
 from terraform-aws-security-group.
 - subnet_ids: subnets the VPC Link's ENIs are placed in (private
 subnets recommended). Wire from terraform-aws-vpc.
 - tags: extra tags merged over module tags for this VPC Link.
EOT
 type = map(object({
 name = string
 security_group_ids = list(string)
 subnet_ids = list(string)
 tags = optional(map(string), {})
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.vpc_links: length(v.security_group_ids) > 0])
 error_message = "Each vpc_links[*].security_group_ids must be non-empty."
 }

 validation {
 condition = alltrue([for k, v in var.vpc_links: length(v.subnet_ids) > 0])
 error_message = "Each vpc_links[*].subnet_ids must be non-empty."
 }
}

###############################################################################
# Universal tail
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to all taggable resources created by this module (the
API, stages, domain names, and VPC links — authorizers, integrations, routes,
route/integration responses, models, deployments, api mappings, and routing
rules are not taggable in API Gateway V2). These merge with provider-level
default_tags; resource tags win on key conflict. Per-item tags on stages,
domain_names and vpc_links merge over this map. The computed tags_all output
reflects the merged set.
EOT
 type = map(string)
 default = {}
}

variable "timeouts" {
 description = <<EOT
Optional Terraform operation timeouts for the API's custom domain names
(aws_apigatewayv2_domain_name is the only resource in this module exposing
configurable timeouts — create default 10m, update default 60m for DNS/ACM
propagation).
EOT
 type = object({
 create = optional(string)
 update = optional(string)
 })
 default = {}
}
