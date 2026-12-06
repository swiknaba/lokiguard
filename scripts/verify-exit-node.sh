#!/bin/bash
set -euo pipefail

#
# LokiGuard Exit Node - Verify a deployment from this machine
# Checks the API and the deployed version, then sends one HTTPS request through each link of the
# subscription that clients such as Shadowrocket import. It uses the Xray version that the exit node pins.
#
# Usage: verify-exit-node.sh --prepare             Check the local tools and build the client image.
#        verify-exit-node.sh API_HOST [VERSION]    Verify the exit node behind API_HOST.
#

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLIENT_IMAGE=lokiguard/exit-node-verify:local
fail() { echo "[VERIFY] $*" >&2; exit 1; }

prepare() {
    command -v jq > /dev/null || fail "jq is required"
    docker build -q -t "$CLIENT_IMAGE" "$ROOT/exit-node/xray-vless" > /dev/null || fail "Docker is required"
}
if [ "${1:-}" = --prepare ]; then
    prepare
    exit 0
fi

API_HOST="${1:?Usage: verify-exit-node.sh API_HOST [VERSION]}"
VERSION="${2:-}"
TEMP=$(mktemp -d)
trap 'rm -rf "$TEMP"' EXIT
prepare

# Traefik can serve a 404 for some seconds after the containers become healthy.
for attempt in $(seq 30); do
    curl -fsS --max-time 10 -o /dev/null "https://$API_HOST/api/healthz" && break
    [ "$attempt" -lt 30 ] || fail "API health check failed"
    sleep 3
done
curl -fsS --max-time 15 "https://$API_HOST/api/subscribe" | base64 -d > "$TEMP/links" ||
    fail "Subscription unavailable"
# The last link has no line break.
echo >> "$TEMP/links"

# Prints an Xray outbound for one share link. Fails if the link does not have the transport
# that the exit node serves, so that a wrong link cannot pass with corrected settings.
outbound() {
    case $1 in
        vmess://*)
            printf '%s' "${1#vmess://}" | base64 -d | jq -ce '
                if .net != "ws" or .tls != "tls" or (.path | length) == 0 then error("unexpected VMess transport") else . end
                | {protocol: "vmess",
                   settings: {vnext: [{address: .add, port: (.port | tonumber), users: [{id: .id, security: "auto"}]}]},
                   streamSettings: {network: "ws", security: "tls", tlsSettings: {serverName: .sni},
                                    wsSettings: {path: .path, host: .host}}}'
            ;;
        vless://*)
            # The API percent-encodes no character in these values.
            jq -cen --arg link "$1" '$link
                | capture("^vless://(?<id>[^@]+)@(?<host>[^:]+):(?<port>[0-9]+)[?](?<query>[^#]*)")
                | .query |= (split("&") | map(split("=") | {key: .[0], value: .[1]}) | from_entries)
                | if .query.type != "tcp" or .query.security != "reality" then error("unexpected VLESS transport") else . end
                | {protocol: "vless",
                   settings: {vnext: [{address: .host, port: (.port | tonumber),
                                       users: [{id: .id, encryption: "none", flow: .query.flow}]}]},
                   streamSettings: {network: "tcp", security: "reality",
                                    realitySettings: {serverName: .query.sni, fingerprint: .query.fp,
                                                      publicKey: .query.pbk, shortId: .query.sid}}}'
            ;;
        *) return 1 ;;
    esac
}

stealth=0 ghost=0
while IFS= read -r link; do
    [ -n "$link" ] || continue
    # The first VMess entry only shows the version in the client.
    if [[ $link == vmess://* ]]; then
        entry=$(printf '%s' "${link#vmess://}" | base64 -d)
        if [ "$(jq -r .add <<< "$entry")" = 127.0.0.1 ]; then
            name=$(jq -r .ps <<< "$entry")
            [ -z "$VERSION" ] || [[ $name == *"$VERSION"* ]] || fail "The server runs a different version: $name"
            continue
        fi
    fi
    out=$(outbound "$link") || fail "Malformed or unexpected link: ${link%%\?*}"
    name=$(jq -r 'if .protocol == "vless" then "Ghost " + .streamSettings.realitySettings.serverName else "Stealth" end' <<< "$out")
    jq -n --argjson out "$out" '{log: {loglevel: "warning"},
        inbounds: [{listen: "127.0.0.1", port: 10808, protocol: "socks", settings: {udp: false}}],
        outbounds: [$out]}' > "$TEMP/client.json"
    # No proxy variables, so the request can only leave through the SOCKS proxy of the tested link.
    docker run --rm -e HTTPS_PROXY= -e https_proxy= -e ALL_PROXY= -e all_proxy= -e NO_PROXY= -e no_proxy= \
        -v "$TEMP/client.json:/client.json:ro" --entrypoint sh "$CLIENT_IMAGE" -c '
        xray run -config /client.json > /dev/null 2>&1 &
        sleep 2
        curl -fsS -o /dev/null --max-time 20 --socks5-hostname 127.0.0.1:10808 https://www.example.com' ||
        fail "$name: no traffic through this link"
    echo "[VERIFY] $name: OK"
    if [[ $link == vmess://* ]]; then stealth=$((stealth + 1)); else ghost=$((ghost + 1)); fi
done < "$TEMP/links"

[ "$stealth" -gt 0 ] && [ "$ghost" -gt 0 ] || fail "Subscription lacks a Stealth or Ghost link"
echo "[VERIFY] $stealth Stealth and $ghost Ghost links passed"
