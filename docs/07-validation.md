# 07 — Validation

> **Outcome** Per-pass health workflow established
> **Time** ~5 min · ongoing
> **Prerequisites** Whole stack operational

```bash
sudo ./scripts/verify-identity-stack.sh
```

## Manual checks

```bash
# Authentik health
curl -ks https://authentik.inet.<your-domain>/-/health/live/

# Supabase Studio reachable
curl -sIk https://supabase.inet.<your-domain> | head -3

# LDAP sync running
# In Authentik UI: Directory → Federation & Social login → AD-Source → "Last sync" within last 10 min
```

## Where to next

← [06](06-migration-runbook.md) → (last) ↑ [Index](README.md)
