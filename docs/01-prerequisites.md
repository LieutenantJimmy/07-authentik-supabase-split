# 01 — Prerequisites

> **Outcome** Sizing decided, secrets escrow plan, decision: clean install vs migration from mixed-tenant
> **Time** ~15 min reading
> **Prerequisites** None

## Sizing

| Service | RAM | Disk | Notes |
|---|---|---|---|
| Authentik (CT) | 1.5 GB | 8 GB | Authentik stack fits comfortably |
| Supabase (VM) | 4 GB | 80 GB | 13 containers, Postgres + storage |

## Why split (skip if greenfield)

If you already have Authentik + Supabase running together, [the project README](../README.md#why-split-at-all-the-if-it-aint-broke-question) explains the trade-offs. TL;DR: independent upgrade cycles, separate failure domains, cleaner config.

If greenfield: build them split from day one. Skip [doc 06](06-migration-runbook.md).

## Secrets to plan for

Both stacks bootstrap with secrets you must capture immediately:

**Authentik:**
- Bootstrap admin password (set during `ak` first-run)
- Recovery codes
- LDAP source bind password (if syncing from AD)

**Supabase:**
- POSTGRES_PASSWORD
- JWT_SECRET
- ANON_KEY + SERVICE_ROLE_KEY
- DASHBOARD_USERNAME + DASHBOARD_PASSWORD
- VAULT_ENC_KEY + PG_META_CRYPTO_KEY + SECRET_KEY_BASE
- S3_ACCESS_KEY_ID + S3_ACCESS_KEY_SECRET (Supabase storage MinIO)
- MINIO_ROOT_PASSWORD

All into [project 99](../../99-credentials/) before the stack is reachable from anywhere.

## Validation

- [ ] Sizing confirmed
- [ ] Decision: greenfield split or migrating from mixed-tenant
- [ ] Secrets vault plan in place

## Where to next

← (first) → [02 — Authentik](02-authentik-ct.md) ↑ [Index](README.md)
