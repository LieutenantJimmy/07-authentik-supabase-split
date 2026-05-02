# 06 — Migration: mixed → split

> **Outcome** Authentik in dedicated CT, Supabase in dedicated VM, no data loss, all OIDC clients reconnected, old mixed-tenant VM wiped
> **Time** ~6 hours maintenance window
> **Prerequisites** Source mixed-tenant deployment running · destination CT + VM provisioned ([02](02-authentik-ct.md) + [03](03-supabase-vm.md)) · secrets escrowed
> **Skip if**: greenfield install (you don't have a mixed-tenant to migrate from)

## High-level

```mermaid
flowchart LR
    BACKUP[Pre-flight backups<br/>+ secrets escrow] --> STOP[Stop mixed stack]
    STOP --> AUTH_RESTORE[Restore Authentik to new CT]
    AUTH_RESTORE --> CLIENTS[Re-point OIDC clients to new Authentik URL]
    CLIENTS --> WIPE[Wipe old VM]
    WIPE --> SUPA_FRESH[Provision fresh Supabase VM with original VMID + IP]
    SUPA_FRESH --> SUPA_RESTORE[Restore Supabase from pg_dump + storage volume]
    SUPA_RESTORE --> VERIFY[Verify all clients reconnect]
```

## Step 1 — Backups

```bash
# Authentik export
docker compose exec authentik ak export-blueprint > /backup/authentik-blueprint.yaml
docker compose exec postgresql pg_dump -U authentik authentik > /backup/authentik-db.sql

# Supabase Postgres dump
docker compose exec db pg_dumpall -U postgres > /backup/supabase-db.sql

# Supabase storage volume snapshot
tar czf /backup/supabase-storage.tar.gz /opt/supabase/docker/volumes/storage
```

Copy all four to a safe location OFF the source VM.

## Step 2 — Secrets escrow

Verify in your vault: every secret from [doc 01](01-prerequisites.md) prerequisites list. Authentik PG_PASS + AUTHENTIK_SECRET_KEY. All Supabase env vars.

## Step 3 — Stop the mixed stack

```bash
# On the source VM
cd /opt/mixed-stack
docker compose down
```

## Step 4 — Restore Authentik to new CT

On the new CT 4153 (provisioned per [doc 02](02-authentik-ct.md)):

```bash
# Use the SAME PG_PASS + AUTHENTIK_SECRET_KEY from the source — otherwise sessions invalidate
cp /backup/authentik-db.sql /opt/authentik/
docker compose up -d postgresql
sleep 30
docker compose exec -T postgresql psql -U authentik -d authentik < /opt/authentik/authentik-db.sql
docker compose up -d
```

## Step 5 — Re-point OIDC clients

For each client (Open WebUI, Grafana, etc.): change the OIDC discovery URL to the new Authentik host:
- Old: `https://supabase-host:9000/application/o/<slug>/.well-known/openid-configuration`
- New: `https://authentik.inet.<your-domain>/application/o/<slug>/.well-known/openid-configuration`

Test each client login.

## Step 6 — Wipe old VM, recreate fresh

```bash
# On PVE host
qm stop 4150
qm destroy 4150 --purge

# Recreate per doc 03 — same VMID + IP preserves DNS + NPM proxy host config
```

## Step 7 — Restore Supabase to fresh VM

```bash
# After fresh Ubuntu install + Docker per doc 03
cd /opt/supabase/docker
cp /backup/supabase-db.sql .
cp /backup/supabase-storage.tar.gz .

# Use the SAME .env values as before — otherwise existing JWT tokens invalidate
docker compose up -d db
sleep 30
docker compose exec -T db psql -U postgres < ./supabase-db.sql

# Restore storage volume
tar xzf ./supabase-storage.tar.gz -C /

docker compose up -d
```

## Step 8 — Verify

- [ ] Open WebUI OIDC login works
- [ ] Supabase Studio reachable + data visible
- [ ] Website (example.com / status site) still talking to Supabase

## Where to next

← [05](05-oidc-client-openwebui.md) → [07 — Validation](07-validation.md) ↑ [Index](README.md)
