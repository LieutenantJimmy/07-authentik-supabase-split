# 05 — OIDC client: Open WebUI

> **Outcome** Open WebUI uses Authentik OIDC for sign-in, AD users can log into Open WebUI with their AD credentials
> **Time** ~15 min
> **Prerequisites** [04 — LDAP source](04-ldap-source.md) · Open WebUI deployed (see [project 11](../../11-selfhost-services/))

## Create the OIDC provider in Authentik

Authentik UI → Applications → Providers → Create → OAuth2/OpenID Provider:

- Name: `Open WebUI`
- Client ID: auto-generated, **save it**
- Client Secret: auto-generated, **save it**
- Authorization flow: `default-provider-authorization-explicit-consent`
- Redirect URIs/Origins: `https://chat.<your-domain>/oauth/oidc/callback`
- Signing Key: the default cert
- Scopes: openid, email, profile

Save.

## Create the application

Authentik UI → Applications → Applications → Create:

- Name: `Open WebUI`
- Slug: `openwebui`
- Provider: `Open WebUI` (the one you just created)
- Launch URL: `https://chat.<your-domain>`

## Configure Open WebUI to use it

In Open WebUI's `.env`:

```
ENABLE_OAUTH_SIGNUP=true
OAUTH_PROVIDER_NAME=Authentik
OPENID_PROVIDER_URL=https://authentik.inet.<your-domain>/application/o/openwebui/.well-known/openid-configuration
OAUTH_CLIENT_ID=<from above>
OAUTH_CLIENT_SECRET=<from above>
OAUTH_SCOPES=openid email profile
```

Restart Open WebUI.

## Test

Visit `https://chat.<your-domain>`. The login page should now have an "Authentik" button. Click it → Authentik prompts for credentials → after auth, redirected back to Open WebUI logged in.

## Validation

- [ ] Open WebUI login page shows the Authentik option
- [ ] OIDC login round-trip works for an AD user
- [ ] After successful login: user exists in Open WebUI Admin → Users

## Where to next

← [04](04-ldap-source.md) → [06 — Migration](06-migration-runbook.md) ↑ [Index](README.md)
