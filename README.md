# Authentik + Supabase — split-tenant migration

> [!NOTE]
> **Status** Live · Authentik on CT 4153 (Alpine) · Supabase on VM 4150 (Ubuntu) — split executed 2026-04-19
> **Layer** Identity / Data
> **Public-ready** No · needs generalization pass before publishing
> **Target repo** `github.com/LieutenantJimmy/07-authentik-supabase-split`
> **Card text** *"OIDC IdP and self-hosted backend started life sharing one VM. They were stepping on each other. Documented split into a dedicated Alpine container for Authentik and a fresh Ubuntu VM for Supabase."*

## Contents

- [At a glance](#at-a-glance)
- [The brief](#the-brief)
- [Architecture](#architecture)
- [Decisions journal](#decisions-journal)
- [Phases — mixed tenant → split](#phases--mixed-tenant--split)
- [What I learned](#what-i-learned)
- [What I'd do differently](#what-id-do-differently)
- [Limitations + disclaimers](#limitations--disclaimers)
- [References](#references)

---

## At a glance

Two services that started life sharing **one VM (4150)** as a mixed-tenant Docker stack and got **split into independent infrastructure** on 2026-04-19. Now: **Authentik** (the OIDC identity provider for Open WebUI and other web services) lives in a dedicated Alpine LXC (CT 4153, `authentik-01`); **Supabase** (the self-hosted Postgres + auth + REST + realtime + storage backend used by example.com and side projects) lives in a fresh Ubuntu 24.04 VM (VM 4150, rebuilt from scratch).

The split is the headline story. The original mixed-tenant arrangement was working but causing friction on every Docker upgrade — Authentik's container churn would force Supabase restarts and vice versa. Splitting them was a textbook example of **TBZ Module 158: Plan and Execute Software Migration** (active in Y2S2): pre-flight backup of both services' state, dependency-ordered cutover, post-migration verification, no data loss.

---

## The brief

What needed to be true after the split:

- **Independent upgrade cycles.** Authentik upgrades shouldn't restart Supabase, and vice versa.
- **Zero data loss.** Authentik users + groups + applications + tokens preserved. Supabase database preserved. JWTs that were already issued continue to validate.
- **Single migration window.** A full afternoon, with both services back online before evening.
- **Cleaner host shapes.** Authentik on Alpine because Authentik fits in 1 GB RAM and Alpine boots in 5 seconds. Supabase on Ubuntu because the official Supabase docker-compose target is Ubuntu and that's the path of least operational surprise.

---

## Architecture

```mermaid
flowchart TB
    subgraph BEFORE["Before · 2026-04-12 → 2026-04-19"]
        VM_OLD[VM 4150 · Ubuntu<br/>192.0.2.150]
        DOCKER[Docker stack]
        AUTH_OLD[Authentik containers]
        SUPA_OLD[Supabase containers x13]
        VM_OLD --- DOCKER
        DOCKER --- AUTH_OLD
        DOCKER --- SUPA_OLD
    end

    subgraph AFTER["After · 2026-04-19+"]
        AUTH_NEW[authentik-01 · CT 4153<br/>192.0.2.153 · Alpine 3.22<br/>Authentik 2025.4.4]
        SUPA_NEW[supabase-01 · VM 4150<br/>192.0.2.150 · Ubuntu 24.04<br/>fresh install]
    end

    BEFORE -.split 2026-04-19.-> AFTER

    classDef oldstate fill:#3a2a1a,stroke:#f59e0b,color:#fef3c7
    classDef newstate fill:#1e3a3f,stroke:#34d399,color:#d1fae5
    class BEFORE,VM_OLD,DOCKER,AUTH_OLD,SUPA_OLD oldstate
    class AFTER,AUTH_NEW,SUPA_NEW newstate
```

### Authentik responsibilities (post-split)

- **OIDC IdP** for Open WebUI (`chat.example.com`)
- Federation source for any web service that supports OIDC
- LDAP source pointing at the on-prem AD (so Authentik users mirror AD users)
- Public access: `authentik.inet.example.com` via NPM-internal

### Supabase responsibilities (post-split)

- Postgres backend for example.com website (guestbook, contact form, analytics)
- Auth provider for app-side accounts that don't go through Authentik
- REST API + realtime channels for the status site + main site
- Object storage (the MinIO subset of Supabase)

---

## Decisions journal

### Why split at all (the "if it ain't broke" question)

The mixed-tenant Docker stack worked. Both services were running. Why touch it?

| Pain point on the mixed tenant | Why it was costing me |
|---|---|
| Authentik upgrade = `docker compose up -d` for the whole stack = Supabase restart | Site would 5xx for ~30s every time I patched Authentik |
| Supabase upgrade required adjusting shared `.env` variables | Risk of Authentik losing config in the shuffle |
| Authentik's PostgreSQL container fought Supabase's PostgreSQL container for resource scheduling | Random query latency spikes |
| One backup snapshot covered both services | Couldn't restore one without the other |
| Two services failing simultaneously = compound debugging | "Is it Authentik or Supabase or both?" |

> [!IMPORTANT]
> **Picked the split.** The day-to-day operational tax was small per-incident but constant. Splitting the services into independent infrastructure paid back the migration cost in roughly two weeks of operational simplicity.

### Why Alpine for Authentik, Ubuntu for Supabase

Different services, different best-fit OS:

**Authentik on Alpine** because:
- Authentik fits in 1 GB RAM with the official Docker images
- Alpine LXC boots in ~5 seconds
- Smaller package footprint = smaller patch surface
- Authentik's official Docker support runs cleanly on Alpine via `apk add docker docker-compose`

**Supabase on Ubuntu** because:
- Supabase ships official `docker-compose.yml` targeted at Ubuntu (most-tested path)
- Supabase has 13 containers and benefits from more RAM headroom (4 GB+)
- Ubuntu's broader package ecosystem handles edge cases that pop up with image-pull retries, network plugins, etc.
- Going against the official deployment path on Supabase is asking for trouble

### Why CT for Authentik, VM for Supabase

Same reasoning, expressed at the virtualization layer:

| | CT (LXC) | VM (KVM) |
|---|---|---|
| Boot time | seconds | tens of seconds |
| Memory overhead | minimal | per-VM kernel overhead |
| Docker support | needs `nesting=1` | works natively |
| Hardware passthrough | limited | full |
| Workload | small services that fit OS-paradigm | anything that needs a full kernel |

Authentik in a Docker-on-LXC fits Authentik's footprint exactly. Supabase as a VM gives it a full kernel + 4 GB RAM headroom + room to grow without LXC quirks.

### Why fresh Ubuntu install for Supabase, not in-place reconfigure

When the split happened, two paths for Supabase:

1. **Surgically remove Authentik** from VM 4150's Docker stack, leave Supabase running.
2. **Wipe VM 4150 completely**, reinstall Ubuntu 24.04, restore Supabase from backup, leave Authentik out entirely.

Picked option 2. Reasons:

- Surgical removal leaves traces — orphaned config, abandoned volumes, lingering env vars. Operational debt.
- Fresh install is reproducible — the steps to bring Supabase up are documented as "Ubuntu 24.04 → install Docker → restore from backup → start" instead of "modify the existing tangle".
- The VM was due an OS upgrade anyway. Migration was the cheap moment.

The `04-Realisieren-Supabase.md` original doc became "superseded" status (kept for historical context); the new state is documented in `04-Realisieren-Authentik-Supabase-Split.md`.

### Why Authentik talks to AD via LDAP (not standalone)

Authentik can manage its own user database. If it did, I'd have two parallel user lists to maintain — one in AD for Windows/VPN identity, one in Authentik for web SSO. That's exactly the "two passwords per user" anti-pattern.

Configured Authentik with an **LDAP source pointing at the AD DC** (`ad-01`). Users created in AD appear in Authentik. Group memberships sync. Password changes in AD propagate via LDAP bind. One identity, one password, two surfaces.

> [!NOTE]
> **The exception** is the failed RADIUS attempt for VPN auth — see [project 04](https://github.com/LieutenantJimmy/04-strongswan-vpn-ad#why-not-run-authentik-as-the-radius-backend-the-failed-attempt). Authentik can be a RADIUS server but its identity backends don't expose NT hashes, which EAP-MSCHAPv2 needs. So VPN auth had to go local-on-strongSwan instead. That's the one place where the unified-identity story has a documented gap.

---

## Phases — mixed tenant → split

```mermaid
gantt
    title Authentik + Supabase split
    dateFormat YYYY-MM-DD
    axisFormat %b %d

    section Phase 1 (mixed tenant)
    Original docker stack on VM 4150     :2026-04-12, 7d

    section Phase 2 (planning)
    Decision to split documented         :crit, 2026-04-19, 1d
    Backup both services                 :crit, 2026-04-19, 1d

    section Phase 3 (split execution)
    CT 4153 created (Alpine)             :crit, 2026-04-19, 1d
    Authentik restored to CT 4153        :crit, 2026-04-19, 1d
    OIDC clients re-pointed              :crit, 2026-04-19, 1d
    VM 4150 wiped + Ubuntu reinstalled   :crit, 2026-04-19, 1d
    Supabase restored to fresh VM 4150   :crit, 2026-04-19, 1d

    section Phase 4 (validation)
    Open WebUI OIDC login verified       :2026-04-19, 1d
    example.com + status site verified    :2026-04-19, 1d
    Old docker stack archived            :2026-04-20, 1d
```

### Phase 1 — Mixed tenant (2026-04-12 → 2026-04-19)

Original setup: VM 4150 (`supabase-1a`) running both services as a single Docker Compose stack. Authentik containers + Supabase's 13 containers + a shared Postgres + a shared Redis. Worked, but every upgrade rippled.

### Phase 2 — Planning + escrow (2026-04-19, AM)

Decision documented in `04-Realisieren-Authentik-Supabase-Split.md`. Pre-flight escrow:

- Authentik backup: `ak export-blueprint` for the configuration, plus a Postgres dump of the Authentik DB
- Supabase backup: full `pg_dump` of the Supabase Postgres + storage volume snapshot
- All secrets (JWT_SECRET, ANON_KEY, SERVICE_ROLE_KEY, POSTGRES_PASSWORD, etc.) verified in offline credentials vault and offline copy

### Phase 3 — Execution (2026-04-19, PM)

Roughly six hours from "stop the docker stack" to "everything verified working":

1. **Stop the mixed-tenant Docker stack** on VM 4150. Both services down.
2. **Create CT 4153** on homelab-host — Alpine 3.22 LXC, 2 vCPU, 1.5 GB RAM, 8 GB disk. Install Docker via `apk add docker docker-cli-compose`.
3. **Restore Authentik** to CT 4153: pull the official Authentik docker-compose, point at the backup Postgres dump, import the blueprint config. Verify the admin UI comes up at `https://authentik.inet.example.com`.
4. **Re-point OIDC clients** to the new Authentik host. Open WebUI is the main client; verify SSO login works.
5. **Wipe VM 4150**: shut down, delete, recreate as fresh Ubuntu 24.04 VM with same VMID + same IP (preserves DNS + NPM proxy host config).
6. **Restore Supabase** to fresh VM 4150: install Docker, pull the official Supabase docker-compose, restore Postgres from `pg_dump`, restore storage volume from snapshot, start the stack.
7. **Verify example.com + status.example.com** still talking to Supabase. Guestbook reads, contact form posts.

### Phase 4 — Validation + cleanup (2026-04-19 evening, 2026-04-20)

Open WebUI login via Authentik OIDC: works. Guestbook write on example.com: works. Status site Supabase realtime channel: works. Old docker-compose configs archived for reference. Supersedes header added to the original `04-Realisieren-Supabase.md`.

---

## What I learned

**"It's working" is not the same as "it's working well".** The mixed-tenant arrangement passed every external test — the services were up, users could log in, data was there. But the per-upgrade friction tax was real and constant. Sometimes the right call is to migrate something that "works" because the operational mode is wrong.

**Migration discipline matters more than the destination.** The split itself is unremarkable — two containers/VMs instead of one. The migration was cleaner than expected because the secrets escrow was complete before any destruction happened. Same pattern as the [cluster→homelab-host migration](https://github.com/LieutenantJimmy/01-proxmox-cluster-retired#phase-3--decommission-2026-04-15): document the irreplaceable artifacts first, then move.

**Picking the right OS per service is worth the heterogeneity.** Alpine for Authentik (small, fast), Ubuntu for Supabase (matches the upstream's tested path). The "all my LXCs run the same OS for consistency" instinct is mostly cosmetic.

**LDAP-as-source is the right Authentik pattern when you have AD.** Avoids the "two parallel user lists" trap. Authentik becomes the OIDC face of AD, not an alternate identity store.

---

## What I'd do differently

**Don't co-tenant identity and data services in the first place.** The mixed-tenant arrangement should have been a dedicated-services-from-day-one design. The migration was unnecessary work that never needed to exist if I'd split them initially.

**Pre-stage the new infrastructure before stopping the old.** I stopped the mixed stack first, then built the new containers. Building the new infrastructure first (in parallel, on different IPs) and then doing a near-instant DNS cutover would have minimized the window where neither was available. Acceptable for a homelab, but the better pattern.

**Automate the OIDC client re-pointing.** Re-pointing Open WebUI to the new Authentik was manual config edits. With more OIDC clients (which is the direction the homelab is moving), this becomes a chore. A small Ansible task or even a `sed` script would close the gap.

---

## Limitations + disclaimers

> [!WARNING]

| Choice | Trade-off |
|---|---|
| Single Authentik instance | If `authentik-01` dies, all OIDC logins fail until restored |
| Single Supabase instance | Same — single Supabase = single point of failure for the website |
| LDAP-as-source synced from AD | Authentik depends on AD DC being reachable; AD outage breaks Authentik logins for new sessions (cached sessions survive) |
| Self-hosted Supabase | The official Supabase Cloud has automatic backups + scaling for free; self-hosting is for ownership, not operational simplicity |

---

## References

### Project cross-links

- [02 — the homelab host hypervisor](https://github.com/LieutenantJimmy/02-homelab-host) — both `authentik-01` and `supabase-01` run here
- [06 — Windows AD + Intune](https://github.com/LieutenantJimmy/06-windows-ad-intune-hybrid) — Authentik's LDAP source points at the AD DC
- [04 — strongSwan VPN](https://github.com/LieutenantJimmy/04-strongswan-vpn-ad) — the failed RADIUS-via-Authentik attempt
- [10 — Status site](https://github.com/LieutenantJimmy/10-status-site) — Supabase backend for guestbook, analytics, contact form
- [11 — Selfhost services](https://github.com/LieutenantJimmy/11-selfhost-services) — Open WebUI uses Authentik OIDC

### Source documents

Private working notes from the homelab build (the IPERKA dump) are kept off the public release.


### Upstream

- [Authentik documentation](https://goauthentik.io/docs/)
- [Supabase self-hosting guide](https://supabase.com/docs/guides/self-hosting/docker)
- [OIDC specification](https://openid.net/specs/openid-connect-core-1_0.html)
