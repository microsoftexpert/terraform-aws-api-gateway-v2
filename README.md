# 🟧 AWS **API Gateway V2** Terraform Module

> **A deeply-typed composite module for Amazon API Gateway Version 2 — HTTP APIs and WebSocket APIs, authorizers, integrations, routes, stages, custom domains, VPC Links, and migration routing rules, always access-logged and never silently unauthenticated.** Built for the AWS provider **v6.x**.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)
![aws](https://img.shields.io/badge/aws-6.x-FF9900)
![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![type](https://img.shields.io/badge/type-composite-8957E5)
![resources](https://img.shields.io/badge/resources-13-2E7D32)

---

## 🧩 Overview

- 🌐 Creates one **`aws_apigatewayv2_api`** — either an **HTTP API** (modern, cheap, low-latency REST-style proxy) or a **WebSocket API** (persistent bidirectional connections, unique to API Gateway V2)
- 🔐 **Authorizers** — JWT (Cognito/OIDC) or Lambda REQUEST authorizers, wired to routes by key
- 🔌 **Integrations** — Lambda proxy, HTTP proxy (public or private via VPC Link), AWS service, or mock backends
- 🚦 **Routes** — path/action-based routing with a module-enforced secure-by-default: no route can be left unauthenticated without an explicit, reviewable opt-out flag
- 📦 **Models, deployments, route/integration responses** — full support for WebSocket two-way messaging and JSON Schema request/response validation
- 🪜 **Stages** — always access-logged (no opt-out) with per-route throttling overrides
- 🌍 **Custom domain names** — REGIONAL-only TLS termination (no us-east-1 coupling, unlike CloudFront), with optional mTLS
- 🔗 **VPC Links** — private connectivity from an HTTP API into internal ALB/NLB listeners or Cloud Map services
- 🧭 **Routing rules** — incremental, header/path-based migration from a v1 REST API to this HTTP API behind one custom domain

> 💡 **Why it matters:** API Gateway V2 is the front door for most modern serverless and microservice traffic at — getting authorization, access logging, and TLS right by default here means every Lambda-backed API starts from a secure, auditable baseline instead of an opt-in one.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
 subgraph identity["Identity & Access"]
 iamrole["terraform-aws-iam-role"]
 cognito["terraform-aws-cognito"]
 end

 subgraph net["Networking"]
 vpc["terraform-aws-vpc"]
 sg["terraform-aws-security-group"]
 r53["terraform-aws-route53-zone"]
 end

 subgraph lbfam["Load Balancing"]
 lb["terraform-aws-lb"]
 end

 subgraph security["Security"]
 acm["terraform-aws-acm"]
 end

 subgraph observ["Observability"]
 logs["terraform-aws-cloudwatch-log-group"]
 end

 subgraph serverless["Serverless"]
 lambda["terraform-aws-lambda"]
 end

 subgraph v1["Legacy REST"]
 apigwv1["terraform-aws-api-gateway (v1)"]
 end

 apigwv2["terraform-aws-api-gateway-v2"]

 lambda -->|"invoke_arn (integrations, authorizers)"| apigwv2
 acm -->|"certificate_arn (regional)"| apigwv2
 vpc -->|"subnet_ids"| apigwv2
 sg -->|"security_group_ids"| apigwv2
 cognito -->|"user pool endpoint (JWT issuer)"| apigwv2
 logs -->|"log group arn (access logs)"| apigwv2
 lb -->|"listener arn (private HTTP_PROXY)"| apigwv2
 iamrole -->|"credentials_arn"| apigwv2
 apigwv2 -->|"target_domain_name / hosted_zone_id"| r53
 apigwv1 -.->|"routing_rules migration"| apigwv2

 style apigwv2 fill:#FF9900,color:#fff
```

---

## 🧬 What this module builds

```mermaid
flowchart TD
 api["aws_apigatewayv2_api.this
(keystone)"]

 authz["aws_apigatewayv2_authorizer.this
(for_each authorizers)"]
 integ["aws_apigatewayv2_integration.this
(for_each integrations)"]
 route["aws_apigatewayv2_route.this
(for_each routes)"]
 routeresp["aws_apigatewayv2_route_response.this
(for_each route_responses)"]
 integresp["aws_apigatewayv2_integration_response.this
(for_each integration_responses)"]
 model["aws_apigatewayv2_model.this
(for_each models)"]
 deploy["aws_apigatewayv2_deployment.this
(for_each deployments)"]
 stage["aws_apigatewayv2_stage.this
(for_each stages)"]
 domain["aws_apigatewayv2_domain_name.this
(for_each domain_names)"]
 mapping["aws_apigatewayv2_api_mapping.this
(for_each api_mappings)"]
 routingrule["aws_apigatewayv2_routing_rule.this
(for_each routing_rules)"]
 vpclink["aws_apigatewayv2_vpc_link.this
(for_each vpc_links)"]

 api --> authz
 api --> integ
 api --> route
 api --> model
 api --> deploy
 api --> stage
 route --> routeresp
 integ --> integresp
 authz -.->|authorizer_id| route
 integ -.->|target = integrations/id| route
 vpclink -.->|connection_id| integ
 deploy -.->|deployment_id| stage
 stage -.->|stage| mapping
 domain -.->|domain_name| mapping
 domain -.->|domain_name| routingrule

 style api fill:#FF9900,color:#fff
```

---

## ✅ Provider / Versions

- Terraform `>= 1.12.0`
- `hashicorp/aws >= 6.0, < 7.0`

---

## 🔑 Required IAM Permissions

| Action | Required for | Notes |
|---|---|---|
| `apigateway:GET`, `apigateway:POST`, `apigateway:PUT`, `apigateway:PATCH`, `apigateway:DELETE` | Full lifecycle of the API and every child resource | API Gateway's control plane maps IAM actions to HTTP verbs against resource paths (`/apis`, `/apis/{apiId}/routes`, etc.), not per-resource-type action names |
| `apigateway:TagResource`, `apigateway:UntagResource`, `apigateway:GetTags` | Tag management on API, stages, domain names, VPC Links | — |
| `iam:PassRole` | Only when `credentials_arn` is supplied on an integration or authorizer | Passes an execution role to API Gateway |
| `acm:DescribeCertificate` | Read-back of a supplied `certificate_arn` | Only when `domain_names` is populated |
| `logs:DescribeLogGroups` | Read-back of a supplied `access_log_destination_arn` | Every stage, since access logging cannot be disabled |

No service-linked role is auto-created by API Gateway V2. Scope
`apigateway:*` actions to `arn:aws:apigateway:<region>::/apis/<api-id>*` once
the API exists; the initial `POST /apis` cannot be scoped narrower than
`arn:aws:apigateway:<region>::/apis`.

---

## 📋 AWS Prerequisites

- **No service-linked role** required.
- **Account-level CloudWatch Logs role** (`aws_api_gateway_account`, shared
 with API Gateway V1) must exist with `logs:CreateLogGroup`,
 `logs:CreateLogStream`, `logs:PutLogEvents` before `access_log_settings`
 will actually deliver logs — the stage still creates without it, but log
 delivery silently fails. This is an account-wide, one-time setting outside
 this module's remit.
- **Fully regional — no us-east-1 requirement anywhere.** Unlike CloudFront,
 WAFv2 (`CLOUDFRONT` scope), or ACM certs for CloudFront, every resource here
 — including custom domain names (`endpoint_type = "REGIONAL"` is the only
 supported value) — lives in the caller's provider Region.
- **Service quotas:** 600 APIs/account/Region; 300 routes/API; 300
 authorizers/API; 10 custom domain names/account (raisable); 10,000 rps
 burst / 20,000 rps steady-state account-level throttle shared across all
 APIs in the Region unless overridden per stage.

---

## 📁 Module Structure

```
terraform-aws-api-gateway-v2/
├── providers.tf
├── variables.tf
├── main.tf
├── outputs.tf
├── README.md
└── SCOPE.md
```

---

## ⚙️ Quick Start

```hcl
module "orders_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "orders-api"
  protocol_type = "HTTP"

  integrations = {
    orders = {
      integration_type       = "AWS_PROXY"
      integration_uri        = module.orders_lambda.invoke_arn
      payload_format_version = "2.0"
    }
  }

  routes = {
    list_orders = {
      route_key             = "GET /orders"
      integration_key       = "orders"
      allow_unauthenticated = true # public read endpoint — documented opt-out
    }
  }

  stages = {
    default = {
      name                       = "$default"
      auto_deploy                = true
      access_log_destination_arn = module.api_logs.arn
    }
  }

  tags = {
    Environment = "prod"
    Application = "orders"
  }
}
```

---

## 🔌 Cross-Module Contract

### Consumes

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

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` / `arn` | API identifier / ARN | IAM policies, cross-module reference |
| `api_endpoint` | Default execute-api invoke URI | Smoke tests, pre-custom-domain clients |
| `execution_arn` / `stage_execution_arns` | `aws_lambda_permission.source_arn` scope | `terraform-aws-lambda` |
| `invoke_urls` | Map of stage key => full invoke URL | Client configuration |
| `domain_name_target_domain_names` / `domain_name_hosted_zone_ids` | Route 53 alias target | `terraform-aws-route53-zone` |
| `vpc_link_ids` / `vpc_link_arns` | VPC Link identifiers | Internal `vpc_link_key` reference |
| `tags_all` | Merged tags incl. `default_tags` | Governance/audit |

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal HTTP API with a Lambda proxy integration</strong></summary>

```hcl
module "http_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "hello-api"
  protocol_type = "HTTP"

  integrations = {
    hello = {
      integration_type = "AWS_PROXY"
      integration_uri  = module.hello_lambda.invoke_arn
    }
  }

  routes = {
    hello = {
      route_key             = "GET /hello"
      integration_key       = "hello"
      allow_unauthenticated = true
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.hello_logs.arn
    }
  }
}
```
</details>

<details>
<summary><strong>2 · JWT/Cognito-authorized routes</strong></summary>

```hcl
module "secure_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "accounts-api"
  protocol_type = "HTTP"

  authorizers = {
    cognito = {
      name             = "cognito-jwt"
      authorizer_type  = "JWT"
      identity_sources = ["$request.header.Authorization"]
      jwt_configuration = {
        audience = [module.cognito_client.client_id]
        issuer   = "https://${module.cognito_pool.endpoint}"
      }
    }
  }

  integrations = {
    accounts = {
      integration_type = "AWS_PROXY"
      integration_uri  = module.accounts_lambda.invoke_arn
    }
  }

  routes = {
    get_account = {
      route_key          = "GET /accounts/{id}"
      integration_key    = "accounts"
      authorization_type = "JWT"
      authorizer_key     = "cognito"
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.accounts_logs.arn
    }
  }
}
```
</details>

<details>
<summary><strong>3 · Lambda REQUEST authorizer</strong></summary>

```hcl
module "custom_auth_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "partner-api"
  protocol_type = "HTTP"

  authorizers = {
    partner_key = {
      name                              = "partner-api-key"
      authorizer_type                   = "REQUEST"
      authorizer_uri                    = module.authorizer_lambda.invoke_arn
      authorizer_payload_format_version = "2.0"
      identity_sources                  = ["$request.header.x-api-key"]
      enable_simple_responses           = true
    }
  }

  integrations = {
    partner = {
      integration_type = "AWS_PROXY"
      integration_uri  = module.partner_lambda.invoke_arn
    }
  }

  routes = {
    submit = {
      route_key          = "POST /submit"
      integration_key    = "partner"
      authorization_type = "CUSTOM"
      authorizer_key     = "partner_key"
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.partner_logs.arn
    }
  }
}
```
</details>

<details>
<summary><strong>4 · WebSocket API with $connect / $disconnect / $default routes</strong></summary>

```hcl
module "chat_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name                       = "chat-api"
  protocol_type              = "WEBSOCKET"
  route_selection_expression = "$request.body.action"

  integrations = {
    connect_handler    = { integration_type = "AWS_PROXY", integration_uri = module.connect_lambda.invoke_arn }
    disconnect_handler = { integration_type = "AWS_PROXY", integration_uri = module.disconnect_lambda.invoke_arn }
    message_handler    = { integration_type = "AWS_PROXY", integration_uri = module.message_lambda.invoke_arn }
  }

  routes = {
    connect = {
      route_key             = "$connect"
      integration_key       = "connect_handler"
      allow_unauthenticated = true # WebSocket auth is commonly done via a query-string authorizer instead
    }
    disconnect = {
      route_key             = "$disconnect"
      integration_key       = "disconnect_handler"
      allow_unauthenticated = true
    }
    default = {
      route_key             = "$default"
      integration_key       = "message_handler"
      allow_unauthenticated = true
    }
  }

  deployments = {
    initial = { description = "Initial chat API deployment" }
  }

  stages = {
    prod = {
      name                       = "prod"
      auto_deploy                = false
      deployment_key             = "initial"
      access_log_destination_arn = module.chat_logs.arn
      default_route_settings = {
        data_trace_enabled = true
        logging_level      = "INFO"
      }
    }
  }
}
```
</details>

<details>
<summary><strong>5 · Private VPC-Link integration to an internal ALB</strong></summary>

```hcl
module "internal_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "internal-orders-api"
  protocol_type = "HTTP"

  vpc_links = {
    core = {
      name               = "core-vpc-link"
      security_group_ids = [module.vpc_link_sg.id]
      subnet_ids         = module.vpc.private_subnet_ids
    }
  }

  integrations = {
    orders_alb = {
      integration_type   = "HTTP_PROXY"
      integration_uri    = module.internal_alb.listener_arns["https"]
      connection_type    = "VPC_LINK"
      vpc_link_key       = "core"
      integration_method = "ANY"
    }
  }

  routes = {
    proxy = {
      route_key          = "ANY /{proxy+}"
      integration_key    = "orders_alb"
      authorization_type = "AWS_IAM"
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.internal_api_logs.arn
    }
  }
}
```
</details>

<details>
<summary><strong>6 · Custom domain name with ACM (regional) + Route 53 alias</strong></summary>

```hcl
module "public_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "public-orders-api"
  protocol_type = "HTTP"

  integrations = {
    orders = { integration_type = "AWS_PROXY", integration_uri = module.orders_lambda.invoke_arn }
  }

  routes = {
    list_orders = { route_key = "GET /orders", integration_key = "orders", allow_unauthenticated = true }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.orders_logs.arn }
  }

  domain_names = {
    api = {
      domain_name     = "api.example.com"
      certificate_arn = module.api_cert.arn # REGIONAL cert, same Region as this module
    }
  }

  api_mappings = {
    default = {
      domain_name_key = "api"
      stage_key       = "default"
    }
  }

  disable_execute_api_endpoint = true # hardening: custom domain only, once DNS is live
}

resource "aws_route53_record" "api" {
  name    = module.public_api.domain_name_ids["api"]
  type    = "A"
  zone_id = module.dns_zone.zone_id

  alias {
    name                   = module.public_api.domain_name_target_domain_names["api"]
    zone_id                = module.public_api.domain_name_hosted_zone_ids["api"]
    evaluate_target_health = false
  }
}
```
</details>

<details>
<summary><strong>7 · CORS-enabled HTTP API for a browser SPA</strong></summary>

```hcl
module "spa_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "spa-api"
  protocol_type = "HTTP"

  cors_configuration = {
    allow_origins     = ["https://app.example.com"]
    allow_methods     = ["GET", "POST", "OPTIONS"]
    allow_headers     = ["content-type", "authorization"]
    allow_credentials = true
    max_age           = 300
  }

  integrations = {
    api = { integration_type = "AWS_PROXY", integration_uri = module.spa_lambda.invoke_arn }
  }

  routes = {
    proxy = { route_key = "ANY /{proxy+}", integration_key = "api", authorization_type = "JWT", authorizer_key = "cognito" }
  }

  authorizers = {
    cognito = {
      name              = "spa-cognito"
      authorizer_type   = "JWT"
      identity_sources  = ["$request.header.Authorization"]
      jwt_configuration = { audience = [module.cognito_client.client_id], issuer = "https://${module.cognito_pool.endpoint}" }
    }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.spa_logs.arn }
  }
}
```
</details>

<details>
<summary><strong>8 · Access-logged stage with custom throttling and per-route overrides</strong></summary>

```hcl
module "throttled_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "reports-api"
  protocol_type = "HTTP"

  integrations = {
    reports = { integration_type = "AWS_PROXY", integration_uri = module.reports_lambda.invoke_arn }
  }

  routes = {
    heavy_report = {
      route_key             = "POST /reports/heavy"
      integration_key       = "reports"
      allow_unauthenticated = false
      authorization_type    = "AWS_IAM"
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.reports_logs.arn
      default_route_settings = {
        throttling_burst_limit = 50
        throttling_rate_limit  = 20
      }
      route_settings = {
        heavy_report = {
          throttling_burst_limit = 5
          throttling_rate_limit  = 2
        }
      }
    }
  }
}
```
</details>

<details>
<summary><strong>9 · `tags` example — merge with provider `default_tags`</strong></summary>

```hcl
module "tagged_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "billing-api"
  protocol_type = "HTTP"

  integrations = {
    billing = { integration_type = "AWS_PROXY", integration_uri = module.billing_lambda.invoke_arn }
  }

  routes = {
    invoices = { route_key = "GET /invoices", integration_key = "billing", authorization_type = "AWS_IAM" }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.billing_logs.arn }
  }

  # These merge with the caller provider's default_tags block; resource tags
  # win on key conflict. tags_all output reflects the merged result.
  tags = {
    Environment = "prod"
    CostCenter  = "finance-1234"
    DataClass   = "npi-adjacent"
  }
}
```
</details>

<details>
<summary><strong>10 · Secure-by-default opt-out — explicit public route</strong></summary>

```hcl
module "public_health_check" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "status-api"
  protocol_type = "HTTP"

  integrations = {
    health = { integration_type = "AWS_PROXY", integration_uri = module.health_lambda.invoke_arn }
  }

  routes = {
    # Without allow_unauthenticated = true, this route fails validation at
    # plan time — the module refuses to leave a route at authorization_type
    # "NONE" by accident. This is the ONLY way to ship a public route.
    healthz = {
      route_key             = "GET /healthz"
      integration_key       = "health"
      authorization_type    = "NONE"
      allow_unauthenticated = true
    }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.status_logs.arn }
  }
}
```
</details>

<details>
<summary><strong>11 · `for_each` pattern — one API per environment</strong></summary>

```hcl
locals {
  environments = toset(["dev", "staging", "prod"])
}

module "orders_api" {
  for_each = local.environments
  source   = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "orders-api-${each.key}"
  protocol_type = "HTTP"

  integrations = {
    orders = { integration_type = "AWS_PROXY", integration_uri = module.orders_lambda[each.key].invoke_arn }
  }

  routes = {
    list = { route_key = "GET /orders", integration_key = "orders", authorization_type = "AWS_IAM" }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.orders_logs[each.key].arn }
  }

  tags = { Environment = each.key }
}
```
</details>

<details>
<summary><strong>12 · Model + request validation for a JSON payload</strong></summary>

```hcl
module "validated_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "orders-validated-api"
  protocol_type = "HTTP"

  models = {
    order = {
      name = "Order"
      schema = jsonencode({
        "$schema" = "http://json-schema.org/draft-04/schema#"
        title     = "Order"
        type      = "object"
        properties = {
          id       = { type = "string" }
          quantity = { type = "number" }
        }
        required = ["id", "quantity"]
      })
    }
  }

  integrations = {
    orders = { integration_type = "AWS_PROXY", integration_uri = module.orders_lambda.invoke_arn }
  }

  routes = {
    create_order = {
      route_key          = "POST /orders"
      integration_key    = "orders"
      authorization_type = "AWS_IAM"
    }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.orders_logs.arn }
  }
}
```
</details>

<details>
<summary><strong>13 · `import` block — bring an existing API under management</strong></summary>

```hcl
import {
  to = module.orders_api.aws_apigatewayv2_api.this
  id = "a1b2c3d4e5"
}
```
</details>

<details>
<summary><strong>14 · Routing rule — incremental migration from a v1 REST API</strong></summary>

```hcl
module "migration_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "orders-http-api"
  protocol_type = "HTTP"

  integrations = {
    orders = { integration_type = "AWS_PROXY", integration_uri = module.orders_lambda.invoke_arn }
  }

  routes = {
    new_orders = { route_key = "GET /v2/orders", integration_key = "orders", authorization_type = "AWS_IAM" }
  }

  stages = {
    default = { name = "$default", access_log_destination_arn = module.orders_logs.arn }
  }

  domain_names = {
    api = {
      domain_name     = "api.example.com"
      certificate_arn = module.api_cert.arn
    }
  }

  routing_rules = {
    legacy_v1 = {
      domain_name_key  = "api"
      priority         = 10
      match_base_paths = ["v1"]
      target_api_id    = module.legacy_rest_api.id
      target_stage     = "prod"
      strip_base_path  = true
    }
  }
}
```
</details>

<details>
<summary><strong>15 · End-to-end composition — Lambda + Cognito + ACM + VPC + custom domain</strong></summary>

```hcl
module "vpc" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-vpc?ref=v1.0.0"
  name   = "orders-vpc"
  #...
}

module "cognito_pool" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-cognito?ref=v1.0.0"
  name   = "orders-users"
  #...
}

module "api_cert" {
  source      = "git::https://github.com/microsoftexpert/terraform-aws-acm?ref=v1.0.0"
  domain_name = "api.example.com"
  # regional cert — same Region/provider as this module, NOT us-east-1
}

module "orders_lambda" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-lambda?ref=v1.0.0"
  name   = "orders-handler"
  vpc_config = {
    subnet_ids         = module.vpc.private_subnet_ids
    security_group_ids = [module.lambda_sg.id]
  }
  #...
}

module "orders_logs" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-cloudwatch-log-group?ref=v1.0.0"
  name   = "/aws/apigateway/orders-api"
  #...
}

module "orders_api" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-api-gateway-v2?ref=v1.0.0"

  name          = "orders-api"
  protocol_type = "HTTP"

  authorizers = {
    cognito = {
      name             = "orders-cognito"
      authorizer_type  = "JWT"
      identity_sources = ["$request.header.Authorization"]
      jwt_configuration = {
        audience = [module.cognito_pool.client_id]
        issuer   = "https://${module.cognito_pool.endpoint}"
      }
    }
  }

  integrations = {
    orders = {
      integration_type = "AWS_PROXY"
      integration_uri  = module.orders_lambda.invoke_arn
    }
  }

  routes = {
    list_orders = {
      route_key          = "GET /orders"
      integration_key    = "orders"
      authorization_type = "JWT"
      authorizer_key     = "cognito"
    }
    create_order = {
      route_key          = "POST /orders"
      integration_key    = "orders"
      authorization_type = "JWT"
      authorizer_key     = "cognito"
    }
    healthz = {
      route_key             = "GET /healthz"
      integration_key       = "orders"
      allow_unauthenticated = true
    }
  }

  stages = {
    default = {
      name                       = "$default"
      access_log_destination_arn = module.orders_logs.arn
    }
  }

  domain_names = {
    api = {
      domain_name     = "api.example.com"
      certificate_arn = module.api_cert.arn
    }
  }

  api_mappings = {
    default = { domain_name_key = "api", stage_key = "default" }
  }

  disable_execute_api_endpoint = true

  tags = {
    Environment = "prod"
    Application = "orders"
  }
}

resource "aws_lambda_permission" "orders_api_invoke" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = module.orders_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${module.orders_api.execution_arn}/*/*"
}

resource "aws_route53_record" "orders_api" {
  name    = module.orders_api.domain_name_ids["api"]
  type    = "A"
  zone_id = module.dns_zone.zone_id

  alias {
    name                   = module.orders_api.domain_name_target_domain_names["api"]
    zone_id                = module.orders_api.domain_name_hosted_zone_ids["api"]
    evaluate_target_health = false
  }
}
```
</details>

---

## 📥 Inputs

**Core:** `name`, `protocol_type` (FORCE-NEW), `description`, `version_identifier`, `route_selection_expression`, `api_key_selection_expression` (WebSocket), `ip_address_type`, `disable_execute_api_endpoint`, `cors_configuration` (HTTP)

**Authorization:** `authorizers` (JWT/REQUEST), `routes[*].authorization_type` / `authorizer_key` / `allow_unauthenticated`

**Backends:** `integrations` (AWS_PROXY/HTTP_PROXY/MOCK/AWS/HTTP), `vpc_links` (private connectivity)

**Routing:** `routes`, `route_responses`, `integration_responses`, `models`

**Deployment:** `deployments`, `stages` (always access-logged)

**Custom domains:** `domain_names` (REGIONAL, TLS_1_2), `api_mappings`, `routing_rules` (v1 migration)

**Tail:** `tags`, `timeouts` (domain name create/update only)

---

## 🧾 Outputs

- `id`, `arn`, `name` — primary API identity
- `api_endpoint`, `execution_arn`, `invoke_urls` — invocation
- `authorizer_ids`, `integration_ids`, `route_ids` — child resource ID maps
- `stage_ids`, `stage_arns`, `stage_execution_arns` — stage identity, keyed by `stages` map key
- `domain_name_ids`, `domain_name_arns`, `domain_name_target_domain_names`, `domain_name_hosted_zone_ids` — custom domain identity + Route 53 alias inputs
- `vpc_link_ids`, `vpc_link_arns` — VPC Link identity
- `tags_all` — merged tags including provider `default_tags`

No output is `sensitive = true` — this module manages no secrets (JWT
issuers/audiences and Lambda ARNs are not credentials).

---

## 🧠 Architecture Notes

- **ARN format:** `arn:aws:apigateway:<region>::/apis/<api-id>`. Stage ARNs
 extend this with `/stages/<stage-name>`. Domain name ARNs use
 `arn:aws:apigateway:<region>::/domainnames/<domain-name>`.
- **`protocol_type` is effectively FORCE-NEW** — AWS does not support
 converting HTTP <-> WebSocket after creation.
- **`tags` / `tags_all` / `default_tags`** — only `aws_apigatewayv2_api`,
 `aws_apigatewayv2_stage`, `aws_apigatewayv2_domain_name`, and
 `aws_apigatewayv2_vpc_link` are taggable. Resource tags win over
 `default_tags` on key conflict.
- **Eventual consistency:** a newly created `aws_apigatewayv2_api` is
 immediately usable; custom domain name DNS propagation (Route 53 alias +
 ACM validation) is the primary source of "not found yet" errors
 post-apply, not the API Gateway resources themselves.
- **Destroy ordering:** `aws_apigatewayv2_vpc_link` ENIs must fully detach
 before the owning VPC/subnets can be destroyed; Terraform's dependency
 graph (via `vpc_link_key`) handles this automatically within one apply.
- **No us-east-1 requirement** anywhere in this module — API Gateway V2
 custom domains are REGIONAL-only, unlike CloudFront/ACM-for-CloudFront.

---

## 🧱 Design Principles

- **Access logging cannot be disabled.** `stages[*].access_log_destination_arn`
 is a required field with no empty-string default — there is no opt-out.
- **Unauthenticated routes require an explicit, reviewable flag.**
 `authorization_type = "NONE"` only survives `terraform plan` when
 `allow_unauthenticated = true` is also set — a module-level gate with no
 provider-side equivalent, chosen specifically so public routes are
 grep-able in code review.
- **Custom domains are TLS_1_2 by default** (the only value the provider
 currently accepts) and REGIONAL-only (no us-east-1 coupling to manage).
- **CORS is opt-in, not opt-out.** `cors_configuration` defaults to `null`;
 API Gateway adds no CORS headers until a caller explicitly supplies an
 origin allow-list.
- **Lambda invoke permissions are NOT created by this module.** Grant
 `aws_lambda_permission` alongside your Lambda module (see Example 15),
 scoped to this module's `execution_arn` / `stage_execution_arns` output —
 keeping the permission grant next to the function it protects avoids an
 orphaned grant if the API is destroyed independently.

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newawsmodules\terraform-aws-api-gateway-v2
terraform init -backend=false
terraform validate
terraform fmt -check
terraform plan # requires valid AWS credentials (profile/SSO/OIDC) + region
terraform apply
terraform output
```

> ⚠️ Always pin the module source with `?ref=v1.0.0` — never a branch — so a
> later module change cannot silently alter a deployed API's authorization or
> logging posture.

---

## 🧪 Testing

- `terraform init -backend=false` / `terraform validate` / `terraform fmt -check`
 — all pass with zero errors (verified against `hashicorp/aws` v6.54.0).
- Structural-only: no `terraform plan`/`apply` performed as part of authoring
 this module (no AWS credentials in this environment). Run `plan` in a
 non-production account with a least-privilege role before first use.
- `pwsh C:\GitHubCode\Scripts\validate_all_modules.ps1` runs `tflint` +
 `checkov` across the full module library, including this one.

---

## 💬 Example Output

```
$ terraform apply

 # module.orders_api.aws_apigatewayv2_api.this will be created
 # module.orders_api.aws_apigatewayv2_integration.this["orders"] will be created
 # module.orders_api.aws_apigatewayv2_route.this["list_orders"] will be created
 # module.orders_api.aws_apigatewayv2_stage.this["default"] will be created

Plan: 4 to add, 0 to change, 0 to destroy.

Outputs:

api_endpoint = "https://a1b2c3d4e5.execute-api.us-east-2.amazonaws.com"
arn = "arn:aws:apigateway:us-east-2::/apis/a1b2c3d4e5"
invoke_urls = {
 "default" = "https://a1b2c3d4e5.execute-api.us-east-2.amazonaws.com/"
}
```

---

## 🔍 Troubleshooting

- **Route validation fails with "must set allow_unauthenticated = true"** —
 you left a route at `authorization_type = "NONE"` (the default) without
 the explicit opt-out. Either attach an `authorizer_key` with a real
 `authorization_type`, or set `allow_unauthenticated = true` if the route is
 genuinely meant to be public.
- **Stage plan fails with "access_log_destination_arn is required"** — every
 stage in this module must be access-logged; wire a
 `terraform-aws-cloudwatch-log-group` ARN in.
- **Access logs never appear in CloudWatch even though the stage created
 fine** — the account-level API Gateway CloudWatch Logs role
 (`aws_api_gateway_account`) is not configured. This is an account-wide,
 one-time setting outside this module.
- **`AccessDeniedException` on Lambda invoke at request time (not apply
 time)** — the `aws_lambda_permission` grant was not created. This module
 does not create it; add it alongside your Lambda module (see Example 15).
- **Tag drift on every plan** — a `default_tags` / resource `tags` key
 collision at the provider level. Resource tags win; check `tags_all` for
 the merged result and avoid duplicating the same key in both places.
- **Credential-chain failures on `plan`/`apply`** — confirm `AWS_PROFILE` /
 SSO session / OIDC role is active; this module inherits the provider, it
 does not accept credentials as variables.
- **"us-east-1" confusion** — unlike CloudFront/ACM/WAFv2, there is no
 us-east-1 requirement anywhere in this module. Do not create a
 `us_east_1` provider alias for it.
- **Custom domain 403/404 after apply** — check DNS propagation of the
 Route 53 alias record and confirm the ACM certificate is `ISSUED` (not
 still `PENDING_VALIDATION`) before expecting the custom domain to resolve.
- **VPC Link stuck in `PENDING`** — a VPC Link takes several minutes to
 provision ENIs; do not `terraform apply` a dependent integration
 immediately in the same run if you see AWS-side timeouts — Terraform will
 wait, but a first-time creation can take 5-10 minutes.

---

## 🔗 Related Docs

- Amazon API Gateway Developer Guide — HTTP APIs
- Amazon API Gateway Developer Guide — WebSocket APIs
- Terraform Registry — `hashicorp/aws` provider, API Gateway V2 resources
- AWS documentation — custom domain names for API Gateway (regional TLS)
- AWS documentation — VPC Links for private integrations

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
