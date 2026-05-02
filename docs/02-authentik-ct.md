# 02 — Authentik on dedicated CT

> **Outcome** Authentik server + worker + postgres + redis running in a single Alpine LXC, admin login works, accessible via NPM proxy host
> **Time** ~30 min
> **Prerequisites** [01 — Prerequisites](01-prerequisites.md)

## Provision the LXC

```bash
pct create 4153 local:vztmpl/alpine-3.22-default_<version>_amd64.tar.xz \
  --hostname authentik-01 \
  --rootfs ssd-pool:8 \
  --cores 2 --memory 1536 --swap 512 \
  --net0 name=eth0,bridge=vmbr0,ip=192.0.2.153/24,gw=192.0.2.1 \
  --features keyctl=1,nesting=1 \
  --unprivileged 1 --onboot 1 --start 1
```

`nesting=1` required for Docker.

## Install Docker

```bash
pct enter 4153
apk update
apk add docker docker-cli-compose curl
rc-service docker start
rc-update add docker default
```

## Authentik stack

```bash
mkdir -p /opt/authentik
cd /opt/authentik

# Generate bootstrap secrets
PG_PASS="$(openssl rand -hex 32)"
SECRET_KEY="$(openssl rand -base64 60 | tr -d '\n')"

# Save these to your vault NOW
echo "PG_PASS=$PG_PASS" > .env-tobesaved
echo "SECRET_KEY=$SECRET_KEY" >> .env-tobesaved
chmod 600 .env-tobesaved

# Pull the official Authentik docker-compose
curl -L https://goauthentik.io/docker-compose.yml -o docker-compose.yml

# Create .env
cat > .env <<EOF2
PG_PASS=$PG_PASS
AUTHENTIK_SECRET_KEY=$SECRET_KEY
AUTHENTIK_ERROR_REPORTING__ENABLED=false
COMPOSE_PORT_HTTP=9000
COMPOSE_PORT_HTTPS=9443
EOF2

docker compose up -d
```

## First-run admin setup

Visit `http://192.0.2.153:9000/if/flow/initial-setup/`. Set admin password. Save.

## Add NPM proxy host

In your NPM-internal: add proxy host `authentik.inet.<your-domain>` → `192.0.2.153:9000` with the LE wildcard cert.

## Validation

- [ ] Authentik admin UI reachable at `https://authentik.inet.<your-domain>`
- [ ] Login as the admin you just created works
- [ ] `docker compose ps` shows all 4 containers running

## Where to next

← [01](01-prerequisites.md) → [03 — Supabase](03-supabase-vm.md) ↑ [Index](README.md)
