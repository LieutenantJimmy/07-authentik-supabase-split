# 03 — Supabase on dedicated VM

> **Outcome** Supabase self-hosted stack running in a fresh Ubuntu 24.04 VM, accessible via NPM proxy host, dashboard login works
> **Time** ~45 min
> **Prerequisites** [02 — Authentik CT](02-authentik-ct.md) (or skipped if running them in parallel)

## Provision the VM

```bash
qm create 4150 \
  --name supabase-01 --ostype l26 \
  --memory 4096 --cores 4 --machine q35 --bios ovmf \
  --efidisk0 ssd-pool:0,efitype=4m,pre-enrolled-keys=1 \
  --scsihw virtio-scsi-single \
  --scsi0 ssd-pool:80,iothread=1,ssd=1 \
  --net0 virtio,bridge=vmbr0 \
  --boot order=scsi0 \
  --agent 1 --onboot 1
```

Install Ubuntu 24.04 Server. Set hostname `supabase-01`, static IP `192.0.2.150`.

## Install Docker

```bash
apt update && apt install -y ca-certificates curl gnupg lsb-release
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
  > /etc/apt/sources.list.d/docker.list
apt update && apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
```

## Pull Supabase

```bash
git clone --depth 1 https://github.com/supabase/supabase /opt/supabase
cd /opt/supabase/docker
cp .env.example .env
```

## Generate the secrets

```bash
# Generate every secret cleanly
JWT_SECRET=$(openssl rand -base64 48 | tr -d '\n')
ANON_KEY="see https://supabase.com/docs/guides/self-hosting/docker for JWT generation"
SERVICE_ROLE_KEY="same — generate with the JWT helper"
POSTGRES_PASSWORD=$(openssl rand -hex 32)
DASHBOARD_PASSWORD=$(openssl rand -base64 24)
SECRET_KEY_BASE=$(openssl rand -hex 32)
VAULT_ENC_KEY=$(openssl rand -hex 16)
PG_META_CRYPTO_KEY=$(openssl rand -hex 16)
S3_ACCESS_KEY_ID=$(openssl rand -hex 16)
S3_ACCESS_KEY_SECRET=$(openssl rand -hex 24)

# Save IMMEDIATELY to your vault, then edit .env
```

Edit `/opt/supabase/docker/.env` with the generated values. The Supabase JWT secret needs the ANON_KEY + SERVICE_ROLE_KEY computed from the JWT_SECRET — see [Supabase self-hosting docs](https://supabase.com/docs/guides/self-hosting/docker#generate-api-keys) for the JWT generation helper.

## Start the stack

```bash
cd /opt/supabase/docker
docker compose up -d

# Watch
docker compose ps
docker compose logs -f --tail 100
```

13 containers come up. Takes ~3 min on first start.

## NPM proxy host

`supabase.inet.<your-domain>` → `192.0.2.150:8000` (Kong gateway).

## Validation

- [ ] All 13 containers running: `docker compose ps`
- [ ] Studio reachable at `https://supabase.inet.<your-domain>` with DASHBOARD_USERNAME / DASHBOARD_PASSWORD
- [ ] REST API responds: `curl -sk https://supabase.inet.<your-domain>/rest/v1/ -H "apikey: <ANON_KEY>"`

## Where to next

← [02](02-authentik-ct.md) → [04 — LDAP source](04-ldap-source.md) ↑ [Index](README.md)
