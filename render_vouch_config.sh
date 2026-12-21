#!/usr/bin/env bash
# Write vouch/config from vouch/config_template and this folder's .env.
# Copied from fabric-mcp-common/examples/grafana-behind-cilogon. Change it there first.
#
# .env: VOUCH_HOSTNAME, CILOGON_CLIENT_ID, CILOGON_CLIENT_SECRET, VOUCH_JWT_SECRET (required);
#       VOUCH_COOKIE_DOMAIN (default fabric-testbed.net).
#
# VOUCH_JWT_SECRET must be FABRIC's shared Vouch JWT secret: the Core API
# (uis.fabric-testbed.net) decodes the fabric-service cookie with it during the role check,
# so a different secret makes every lookup fail and every user gets a 403.
# It is never generated here for that reason.
set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f .env ]]; then
    echo "No .env next to this script; create it first (see the comment at the top)." >&2
    exit 1
fi

value() {
    # Last NAME=value line in .env, without surrounding quotes.
    local line
    line=$(grep -E "^$1=" .env | tail -n 1 || true)
    line=${line#*=}
    line=${line%\"}; line=${line#\"}
    line=${line%\'}; line=${line#\'}
    printf '%s' "$line"
}

require() {
    local v
    v=$(value "$1")
    if [[ -z "$v" || "$v" == your-* ]]; then
        echo "Set $1 in .env" >&2
        exit 1
    fi
    printf '%s' "$v"
}

hostname=$(require VOUCH_HOSTNAME)
cookie_domain=$(value VOUCH_COOKIE_DOMAIN)
cookie_domain=${cookie_domain:-fabric-testbed.net}
client_id=$(require CILOGON_CLIENT_ID)
client_secret=$(require CILOGON_CLIENT_SECRET)
jwt_secret=$(require VOUCH_JWT_SECRET)

escape() { printf '%s' "$1" | sed -e 's/[\/&|]/\\&/g'; }

umask 077
sed -e "s|VOUCH_HOSTNAME|$(escape "$hostname")|g" \
    -e "s|VOUCH_COOKIE_DOMAIN|$(escape "$cookie_domain")|g" \
    -e "s|VOUCH_JWT_SECRET|$(escape "$jwt_secret")|g" \
    -e "s|CILOGON_CLIENT_SECRET|$(escape "$client_secret")|g" \
    -e "s|CILOGON_CLIENT_ID|$(escape "$client_id")|g" \
    vouch/config_template > vouch/config
# The vouch container's user must be able to read it.
chmod 644 vouch/config

echo "Wrote vouch/config for https://$hostname/"
