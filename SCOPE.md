# terraform-aws-api-gateway-v2 — SCOPE

Composite module for a secure-by-default Amazon **API Gateway Version 2** API —
covering both **HTTP APIs** and **WebSocket APIs** — plus the full set of
first-class child resources (authorizers, integrations, routes, route/
integration responses, models, deployments, stages, custom domain names, API
mappings, routing rules, and VPC Links).

- **Module type:** Composite
- **Primary resource (keystone):** `aws_apigatewayv2_api.this`

## In-scope resources

- `aws_apigatewayv2_api` — keystone (the HTTP or WebSocket API)
- `aws_apigatewayv2_authorizer` — JWT or Lambda REQUEST authorizers
- `aws_apigatewayv2_integration` — backend integrations (Lambda proxy, HTTP
  proxy, private VPC Link, AWS service, mock)
- `aws_apigatewayv2_route` — request routing (`route_key` -> `integration`)
- `aws_apigatewayv2_route_response` — WebSocket two-way route responses
- `aws_apigatewayv2_integration_response` — WebSocket integration responses
- `aws_apigatewayv2_model` — request/response JSON Schema models
- `aws_apigatewayv2_deployment` — explicit deployments (WebSocket / manual-
  promotion HTTP stages)
- `aws_apigatewayv2_stage` — deployed stage, always access-logged
- `aws_apigatewayv2_domain_name` — custom domain name (REGIONAL only)
- `aws_apigatewayv2_api_mapping` — binds a stage of this API to a custom domain
- `aws_apigatewayv2_routing_rule` — header/path-based routing rule for
  migrating a custom domain from a v1 REST API to this HTTP API
- `aws_apigatewayv2_vpc_link` — ENIs for private HTTP_PROXY integrations into a
  VPC

## Out-of-scope resources (consumed by reference)

- **Lambda functions** — `integrations[*].integration_uri` /
  `authorizers[*].authorizer_uri` accept a Lambda `invoke_arn` by reference.
  Wire from `terraform-aws-lambda`. **The `aws_lambda_permission` grant that
  allows API Gateway to invoke the function is NOT created by this module** —
  it must be created alongside the Lambda function (typically in
  `terraform-aws-lambda` or at the composition layer) using this module's
  `execution_arn` / `stage_execution_arns` outputs as the `source_arn`.
- **ACM certificates** — `domain_names[*].certificate_arn` accepts a REGIONAL
  ACM certificate ARN. Wire from `terraform-aws-acm`. Unlike CloudFront, API
  Gateway V2 custom domains do NOT use a us-east-1 certificate — the
  certificate must be in the SAME Region as this module.
- **VPC / subnets / security groups** — `vpc_links[*].subnet_ids` /
  `security_group_ids` are consumed by reference. Wire from `terraform-aws-vpc`
  and `terraform-aws-security-group`.
- **Cognito user pools** — `authorizers[*].jwt_configuration.issuer` accepts a
  Cognito user pool's `endpoint` attribute (or any external OIDC issuer URL)
  by reference. Wire from `terraform-aws-cognito`.
- **CloudWatch log groups** — `stages[*].access_log_destination_arn` accepts a
  log group ARN by reference. Wire from `terraform-aws-cloudwatch-log-group`. The
  account-level CloudWatch Logs role for API Gateway (`aws_api_gateway_account`,
  shared across API Gateway V1 and V2) is also out of scope — see AWS
  Prerequisites below.
- **Application/Network Load Balancer listeners** — a private `HTTP_PROXY`
  integration's `integration_uri` accepts an ALB/NLB listener ARN by reference.
  Wire from `terraform-aws-lb`.
- **v1 REST APIs** — `routing_rules[*].target_api_id` / `target_stage`
  reference a v1 REST API and stage by ID/name. Wire from
  `terraform-aws-api-gateway` (the V1 sibling module).

## Consumes

| Input | Type | Source module |
|---|---|---|
| `integrations[*].integration_uri` (Lambda) | `string` (invoke ARN) | `terraform-aws-lambda` |
| `authorizers[*].authorizer_uri` | `string` (invoke ARN) | `terraform-aws-lambda` |
| `integrations[*].integration_uri` (private) | `string` (listener ARN) | `terraform-aws-lb` |
| `domain_names[*].certificate_arn` | `string` (ARN, regional) | `terraform-aws-acm` |
| `vpc_links[*].subnet_ids` | `list(string)` | `terraform-aws-vpc` |
| `vpc_links[*].security_group_ids` | `list(string)` | `terraform-aws-security-group` |
| `authorizers[*].jwt_configuration.issuer` | `string` (URL) | `terraform-aws-cognito` |
| `stages[*].access_log_destination_arn` | `string` (ARN) | `terraform-aws-cloudwatch-log-group` |
| `routing_rules[*].target_api_id` / `target_stage` | `string` | `terraform-aws-api-gateway` (v1) |

## Required IAM permissions

| Action | Required for |
|---|---|
| `apigateway:GET`, `apigateway:POST`, `apigateway:PUT`, `apigateway:PATCH`, `apigateway:DELETE` | Full lifecycle of the API and every child resource — API Gateway's control plane is modeled as an HTTP-verb-mapped resource API (`/apis`, `/apis/{apiId}/routes`, `/apis/{apiId}/integrations`, `/apis/{apiId}/stages`, `/domainnames`, `/vpclinks`, etc.), so IAM actions are the HTTP verb against the target resource path, not per-resource-type action names. |
| `apigateway:TagResource`, `apigateway:UntagResource`, `apigateway:GetTags` | Tag management on the API, stages, domain names, VPC Links |
| `iam:PassRole` | Only if `credentials_arn` (integration/authorizer) is supplied — passes an execution role to API Gateway |
| `acm:DescribeCertificate` | Read-back of a supplied `certificate_arn` when creating `domain_names` |
| `logs:DescribeLogGroups` | Read-back of a supplied `access_log_destination_arn` |

Scope every `apigateway:*` action to the specific API's ARN
(`arn:aws:apigateway:<region>::/apis/<api-id>*`) once the API exists; the
initial `POST /apis` call to create the API itself cannot be scoped narrower
than `arn:aws:apigateway:<region>::/apis`.

## AWS Prerequisites

- **No service-linked role** is required for API Gateway V2.
- **Account-level CloudWatch Logs role** — `aws_api_gateway_account`
  (shared with API Gateway V1) must already point at an IAM role with
  `logs:CreateLogGroup`, `logs:CreateLogStream`, `logs:PutLogEvents` before
  `access_log_settings` will successfully deliver logs; the stage itself will
  still create, but log delivery silently fails without it. This account-level
  setting is out of scope for this module (it is account-wide, not per-API) —
  provision it once per account/Region via a small standalone resource outside
  this module's remit.
- **Region constraint — fully regional, NO us-east-1 requirement.** Unlike
  CloudFront, WAFv2 (`CLOUDFRONT` scope), and ACM certificates consumed by
  CloudFront, every resource in this module — including custom domain names
  (`endpoint_type = "REGIONAL"` is the only supported value) — lives in the
  same Region as the caller's provider. Do not create a `us_east_1` provider
  alias for this module.
- **Service quotas** (soft, per Region unless noted): 600 HTTP/WebSocket APIs
  per account; 300 routes per API; 300 authorizers per API; 10 custom domain
  names per account (can be raised); 20,000 requests/second account-level
  throttle (10,000 burst) shared across all APIs in the Region unless a stage
  sets a tighter/looser `default_route_settings` throttle. Large fan-out
  Lambda-proxy deployments should request a quota increase before go-live.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | API identifier | Any module/resource needing the raw API ID |
| `arn` | API ARN — cross-resource reference type | IAM policies scoping access to this API |
| `api_endpoint` | Default execute-api invoke URI | Route 53 CNAME (pre-custom-domain), smoke tests |
| `execution_arn` | ARN prefix for `aws_lambda_permission.source_arn` | `terraform-aws-lambda` (Lambda resource policy) |
| `invoke_urls` | Map of stage key => full invoke URL | Client configuration, smoke tests |
| `stage_execution_arns` | Map of stage key => execution ARN | `terraform-aws-lambda` (stage-scoped permission) |
| `domain_name_target_domain_names` / `domain_name_hosted_zone_ids` | Alias-record target + zone | `terraform-aws-route53-zone` |
| `vpc_link_ids` / `vpc_link_arns` | VPC Link identifiers | Internal reference by `integrations[*].vpc_link_key`; external monitoring |
| `tags_all` | All tags incl. provider `default_tags` | Governance/audit |

## Provider gotchas

- **`protocol_type` is effectively FORCE-NEW.** The AWS API does not support
  converting an HTTP API to a WebSocket API (or vice versa) after creation;
  any change to `var.protocol_type` replaces the API and every child resource.
- **`authorization_type` / `authorizer_id` consistency is enforced by this
  module's variable validation, not the provider.** The provider will
  silently accept a route with `authorization_type = "JWT"` and no
  `authorizer_id` — the request would then invoke without any authorizer
  check attached, since the type alone does not require the ID at the API
  level. This module's `routes` validation requires `authorizer_key` whenever
  `authorization_type` is `JWT` or `CUSTOM`.
- **`stage.auto_deploy = true` deploys on every apply.** For HTTP APIs (this
  module's default), a `terraform apply` that touches any route or
  integration immediately affects live traffic on that stage — there is no
  separate promotion step. Set `auto_deploy = false` and wire
  `deployment_key` (`aws_apigatewayv2_deployment`) for a stage that requires a
  manual/gated promotion step.
- **`aws_apigatewayv2_deployment` requires at least one route to exist first.**
  This module's `deployments` resource carries an explicit
  `depends_on = [aws_apigatewayv2_route.this, aws_apigatewayv2_integration.this]`
  to avoid the race condition the upstream provider docs warn about.
- **`domain_name_configuration.endpoint_type` only accepts `"REGIONAL"`.**
  There is no EDGE-optimized option for API Gateway V2 custom domains (unlike
  REST APIs / API Gateway V1) — no us-east-1 coupling exists anywhere in this
  module.
- **`security_policy` only accepts `"TLS_1_2"`** as of provider v6.54.0 — the
  module defaults to it and validates against it; a future TLS 1.3 value would
  need a module version bump once AWS ships it.
- **`aws_apigatewayv2_route_response` supports only `route_response_key =
  "$default"`.** WebSocket two-way routes cannot have per-status-code route
  responses; only a single default response is allowed.
- **Advanced WebSocket-only route fields are not exposed by this module
  version:** `request_models`, `request_parameter`, `model_selection_
  expression`, and `route_response_selection_expression` on
  `aws_apigatewayv2_route` are omitted from `var.routes` to keep the common
  HTTP-API path simple. A WebSocket-heavy consumer needing these should treat
  this as a documented gap for a follow-up module minor version.
- **`tags` vs `default_tags`** — only `aws_apigatewayv2_api`,
  `aws_apigatewayv2_stage`, `aws_apigatewayv2_domain_name`, and
  `aws_apigatewayv2_vpc_link` are taggable; authorizers, integrations, routes,
  responses, models, deployments, API mappings, and routing rules are not.
  Resource tags win over `default_tags` on key conflict, as elsewhere in Casey's.
- **Destroy ordering** — `aws_apigatewayv2_vpc_link` destruction can lag
  behind ENI detachment inside the VPC; if this module's VPC Links are
  destroyed in the same apply as their VPC/subnets, expect the VPC Link
  destroy to need to complete first (Terraform's dependency graph handles
  this automatically via the `vpc_link_key` reference, but a manual
  `terraform destroy -target` should always destroy the VPC Link before the
  VPC).

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Stage access logging | ALWAYS ON — `access_log_destination_arn` is a **required** field (no empty-string default); the stage will not `plan` without one | None — access logging cannot be disabled by design. Route to a low-retention log group if logs are unwanted long-term. |
| Route authorization | `authorization_type` defaults to `"NONE"`, but variable validation REQUIRES `allow_unauthenticated = true` to actually leave a route at `NONE` | Explicit `allow_unauthenticated = true` per route (documented, reviewable opt-out) |
| Custom domain TLS | `security_policy` defaults to `"TLS_1_2"` (the provider's only supported value) | None available today — will track the provider once TLS 1.3 ships |
| Default endpoint exposure | `disable_execute_api_endpoint` defaults to `false` (AWS default) — the default endpoint remains reachable until the caller opts into custom-domain-only | Recommended hardening: set `true` once `domain_names` + `api_mappings` are live |
| CORS | `cors_configuration` defaults to `null` (no CORS headers added by API Gateway) — callers must explicitly opt in with an origin allow-list | Set `cors_configuration.allow_origins` explicitly; module description warns against pairing `allow_origins = ["*"]` with `allow_credentials = true` |

## Design decisions

- **One composite owns the API plus every V2 child resource** so a single
  module call can stand up a complete HTTP or WebSocket API — authorizer(s),
  integration(s), route(s), stage(s), and (optionally) a custom domain and
  private VPC Link — without hand-wiring a dozen separate resources across
  modules.
- **`allow_unauthenticated` is a module-only safety gate**, not a provider
  argument, chosen because `authorization_type = "NONE"` is both a valid and
  common configuration (public health-check routes, public static content
  proxies) — the module cannot forbid it outright, but it can force every
  occurrence to be an explicit, grep-able opt-out in the caller's `.tfvars`.
- **`access_log_destination_arn` is required, not optional-with-a-null-
  default**, unlike `terraform-aws-lb`'s `access_logs.bucket` pattern (which
  allows `enabled = false`). API Gateway access logs are cheap, stage-level,
  and foundational to incident response for an API surface — there is no
  documented, defensible reason to ship a stage with logging off, so this
  module does not offer the opt-out at all.
- **Deployments are modeled as an explicit, separate child collection**
  (rather than folded into `stages`) because deployments are optional (HTTP
  APIs manage them implicitly via `auto_deploy`) and, when used, are commonly
  shared or recreated independently of the stage's other settings.
- **`routing_rules` and `vpc_links` are included for completeness** against
  the full V2 resource surface, but are expected to be rare in practice:
  `routing_rules` only matters mid-migration from a v1 REST API, and
  `vpc_links` only matters for private backend integrations.
