#!/usr/bin/env bash
#
# verify-identity-stack.sh — confirm Authentik + Supabase are reachable and healthy.
#
# Configurable:
#   AUTHENTIK_URL — default https://authentik.inet.example.com
#   SUPABASE_URL  — default https://supabase.inet.example.com

set -uo pipefail

AUTHENTIK_URL="${AUTHENTIK_URL:-https://authentik.inet.example.com}"
SUPABASE_URL="${SUPABASE_URL:-https://supabase.inet.example.com}"

PASS=0
FAIL=0
pass() { printf '\033[1;32m[PASS]\033[0m %s\n' "$*"; PASS=$((PASS+1)); }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*"; FAIL=$((FAIL+1)); }

check() {
  local desc="$1" cmd="$2"
  if eval "$cmd" >/dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi
}

check "Authentik healthy"        "curl -fsk -m 5 ${AUTHENTIK_URL}/-/health/live/"
check "Authentik OIDC discovery" "curl -fsk -m 5 ${AUTHENTIK_URL}/application/o/openwebui/.well-known/openid-configuration"
check "Supabase Studio reachable"  "curl -sIk -m 5 ${SUPABASE_URL} | head -1 | grep -qE 'HTTP/2 [23]'"

echo "------------------------"
echo "PASS: $PASS  FAIL: $FAIL"
if [ "$FAIL" -eq 0 ]; then exit 0; else exit 1; fi
