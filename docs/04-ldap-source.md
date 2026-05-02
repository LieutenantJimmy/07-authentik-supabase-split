# 04 — LDAP source: Authentik ← AD

> **Outcome** AD users + groups synced into Authentik on a 5-min schedule, password binds work
> **Time** ~20 min
> **Prerequisites** [02 — Authentik](02-authentik-ct.md) · AD DC reachable from Authentik (see [project 06](../../06-windows-ad-intune-hybrid/))

## Create a service account on AD

On the DC:

```powershell
# Create a service account with read-only LDAP access
New-ADUser -Name "authentik-svc" \
  -SamAccountName "authentik-svc" \
  -UserPrincipalName "authentik-svc@ad.<your-domain>" \
  -AccountPassword (ConvertTo-SecureString "REPLACE_WITH_LONG_PASSWORD" -AsPlainText -Force) \
  -Enabled $true \
  -PasswordNeverExpires $true

# Default Domain Users group has read access — that's enough for LDAP query
```

## Add the LDAP source in Authentik

Authentik UI → Directory → Federation & Social login → Create → LDAP Source:

- Name: `AD-Source`
- Slug: `ad-source`
- Server URI: `ldap://192.0.2.254:389` (your AD DC)
- Bind CN: `CN=authentik-svc,CN=Users,DC=ad,DC=<your-domain>,DC=ch`
- Bind password: the one you just set
- Base DN: `DC=ad,DC=<your-domain>,DC=ch`
- Additional User DN: `CN=Users` (or the OU you scope to)
- User object filter: `(&(objectCategory=person)(objectClass=user)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))`
- Sync users: yes
- Sync groups: yes

Save → trigger initial sync from the source's detail page.

## Verify

Authentik UI → Directory → Users — should show all AD users with source = `ad-source`.

## Validation

- [ ] AD users visible in Authentik
- [ ] Test login: pick an AD user, log into Authentik with `<user>@ad.<your-domain>` + their AD password — should work

## Where to next

← [03](03-supabase-vm.md) → [05 — OIDC client](05-oidc-client-openwebui.md) ↑ [Index](README.md)
