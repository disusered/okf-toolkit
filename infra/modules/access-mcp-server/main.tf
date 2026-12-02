resource "cloudflare_zero_trust_access_application" "server" {
  account_id = var.account_id
  name       = var.application_name
  type       = "self_hosted"
  domain     = var.hostname

  allowed_idps              = var.identity_provider_ids
  auto_redirect_to_identity = length(var.identity_provider_ids) == 1
  app_launcher_visible      = false
  session_duration          = var.session_duration

  enable_binding_cookie    = false
  options_preflight_bypass = false

  destinations = [{
    type = "public"
    uri  = var.hostname
  }]

  oauth_configuration = {
    enabled = true
    dynamic_client_registration = {
      enabled                = true
      allow_any_on_localhost = true
      allow_any_on_loopback  = true
      allowed_uris = concat(
        var.portal == null ? [] : ["https://${var.portal.portal_hostname}/servers-callback"],
        var.allowed_redirect_uris,
        ["https://dash.cloudflare.com/${var.account_id}/one/access-controls/ai-controls/mcp-server/oauth-callback/*"],
      )
    }
    grant = var.grant
  }

  policies = [for index, id in var.policy_ids : { id = id, precedence = index + 1 }]
}

resource "cloudflare_dns_record" "tunnel" {
  count = var.tunnel == null ? 0 : 1

  zone_id = var.tunnel.zone_id
  name    = var.hostname
  type    = "CNAME"
  content = "${var.tunnel.tunnel_id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}

resource "cloudflare_zero_trust_access_ai_controls_mcp_server" "server" {
  count = var.portal == null ? 0 : 1

  account_id         = var.account_id
  id                 = var.portal.server_id
  name               = var.portal.server_name
  hostname           = var.portal.url
  auth_type          = "oauth"
  description        = var.portal.description
  secure_web_gateway = false
}

resource "cloudflare_zero_trust_access_application" "portal_visibility" {
  count = var.portal == null ? 0 : 1

  account_id = var.account_id
  name       = var.portal.visibility_name
  type       = "mcp"

  allowed_idps              = var.identity_provider_ids
  auto_redirect_to_identity = length(var.identity_provider_ids) == 1
  session_duration          = var.session_duration

  destinations = [{
    type          = "via_mcp_server_portal"
    mcp_server_id = cloudflare_zero_trust_access_ai_controls_mcp_server.server[0].id
  }]

  policies = [for index, id in var.policy_ids : { id = id, precedence = index + 1 }]
}
