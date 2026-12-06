#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TEMP=$(mktemp -d)
trap 'rm -rf "$TEMP"' EXIT
umask 077

# These are deterministic, synthetic fixture strings.
key() { printf '%032d' "$1" | base64 | tr -d '\n'; }
key_id() {
    if command -v sha256sum > /dev/null; then printf '%s' "$1" | sha256sum | cut -d' ' -f1
    else printf '%s' "$1" | openssl dgst -sha256 -r | cut -d' ' -f1; fi
}
fail() { echo "$*" >&2; exit 1; }

export SERVER_KEY=$(key 1) CLIENT_KEY=$(key 2) FIXTURE_PSK=$(key 3)
case ${1:-} in
  server)
    mkdir -p "$TEMP/peers" "$TEMP/psks"
    render() { bash "$ROOT/exit-node/wireguard/render-peers.sh" "$@" "$TEMP/peers" "$TEMP/psks"; }
    # Only an absent registry means "no peers".
    render > "$TEMP/rendered" || fail 'Server failed without a registry'
    [[ ! -s "$TEMP/rendered" ]] || fail 'Server rendered peers without a registry'
    mkdir "$TEMP/peers/wireguard-peers.txt"
    if render > /dev/null 2> "$TEMP/log"; then fail 'Server accepted a directory as the registry'; fi
    rmdir "$TEMP/peers/wireguard-peers.txt"
    PSK_FILE="$TEMP/psks/$(key_id "$CLIENT_KEY").presharedkey"
    printf '%s\n' "$FIXTURE_PSK" > "$PSK_FILE"
    printf '%s:%s\n' "$CLIENT_KEY" 10.66.66.2 > "$TEMP/peers/wireguard-peers.txt"
    render > "$TEMP/rendered" 2> "$TEMP/log"
    [[ $(grep -c '^\[Peer\]' "$TEMP/rendered") == 1 ]] || fail 'Expected exactly the registered peer'
    [[ -z $(render --check) ]] || fail 'The validation-only mode printed output'
    grep -Fxq 'AllowedIPs = 10.66.66.2/32' "$TEMP/rendered" || fail 'Registered address missing'
    grep -Fxq "PresharedKey = $FIXTURE_PSK" "$TEMP/rendered" || fail 'PSK missing from the peer'
    chmod 644 "$PSK_FILE"
    if render > /dev/null 2> "$TEMP/log"; then fail 'Server accepted a readable PSK file'; fi
    chmod 600 "$PSK_FILE"
    rm "$PSK_FILE"
    if render > /dev/null 2>> "$TEMP/log"; then fail 'Server started a peer without its PSK'; fi
    if grep -Fq "$FIXTURE_PSK" "$TEMP/log"; then fail 'Renderer logged a PSK'; fi
    ;;
  router)
    export WIREGUARD_DATA_DIR="$TEMP/data" WIREGUARD_CONFIG_DIR="$TEMP/config"
    export WIREGUARD_TEMPLATE="$TEMP/config/wg-fast.conf.template"
    export LOKIGUARD_RUN_DIR="$TEMP/run" EXIT_NODE_API_URL=https://node.example
    export WG_QUICK_CALLS="$TEMP/wg-quick-calls"
    export REGISTER_RESULT='{"assigned_ip":"10.66.66.7"}'
    mkdir -p "$WIREGUARD_DATA_DIR" "$WIREGUARD_CONFIG_DIR" "$TEMP/bin"
    cp "$ROOT/mobile-router/config/wireguard/wg-fast.conf.template" "$WIREGUARD_CONFIG_DIR/"
    printf '%s\n' "$(key 6)" > "$WIREGUARD_DATA_DIR/privatekey"
    export PATH="$TEMP/bin:$PATH"
    cat > "$TEMP/bin/curl" <<'STUB'
#!/bin/bash
case "${*: -1}" in
  */public-key) printf '{"public_key":"%s","endpoint":"192.0.2.2:51820"}\n' "$SERVER_KEY" ;;
  */register-peer) printf '%s\n' "$REGISTER_RESULT" ;;
  */node-info) printf '{"name":"Fixture","location":"Test"}\n' ;;
  *) exit 2 ;;
esac
STUB
    cat > "$TEMP/bin/wg" <<'STUB'
#!/bin/bash
case $1 in
  pubkey) cat > /dev/null; printf '%s\n' "$CLIENT_KEY" ;;
  *) exit 2 ;;
esac
STUB
    cat > "$TEMP/bin/wg-quick" <<'STUB'
#!/bin/bash
printf '%s\n' "$1" >> "$WG_QUICK_CALLS"
# Simulate a parser diagnostic that includes a config line on failure.
if [[ ${WG_QUICK_FAIL:-0} == 1 ]]; then
    printf '%s\n' "$FIXTURE_PSK" >&2
    exit 1
fi
STUB
    chmod +x "$TEMP/bin/"*
    run_client() { bash "$ROOT/mobile-router/scripts/wireguard-client.sh" > "$TEMP/client-log" 2>&1; }
    if run_client; then fail 'Fast started without a PSK file'; fi
    [[ ! -e "$WG_QUICK_CALLS" ]] || fail 'wg-quick ran without a PSK file'
    mkdir -p "$WIREGUARD_DATA_DIR/preshared-keys"
    PSK_FILE="$WIREGUARD_DATA_DIR/preshared-keys/$(key_id "$SERVER_KEY").presharedkey"
    printf '%s\n' "$FIXTURE_PSK" > "$PSK_FILE"
    chmod 644 "$PSK_FILE"
    if run_client; then fail 'Fast accepted a readable PSK file'; fi
    chmod 600 "$PSK_FILE"
    if SERVER_KEY=$(key 7) run_client; then fail 'Fast reused a PSK for a different exit node'; fi
    grep -v '^PresharedKey' "$WIREGUARD_TEMPLATE" > "$TEMP/stale-template"
    if WIREGUARD_TEMPLATE="$TEMP/stale-template" run_client; then fail 'Fast accepted a template that omits the PSK'; fi
    [[ ! -e "$WG_QUICK_CALLS" ]] || fail 'wg-quick ran with an invalid PSK setup'
    if WG_QUICK_FAIL=1 run_client; then fail 'Fast reported success after wg-quick failed'; fi
    if grep -Fq "$FIXTURE_PSK" "$TEMP/client-log"; then fail 'Fast logged a PSK'; fi
    run_client || fail 'Fast did not start with a valid PSK file'
    grep -Fxq "PresharedKey = $FIXTURE_PSK" "$WIREGUARD_CONFIG_DIR/wg0.conf" || fail 'PSK missing from the router config'
    grep -Fxq 'Address = 10.66.66.7/32' "$WIREGUARD_CONFIG_DIR/wg0.conf" || fail 'Assigned address missing'
    ruby -e 'abort "Insecure config permissions" unless (File.stat(ARGV[0]).mode & 0777) == 0600' "$WIREGUARD_CONFIG_DIR/wg0.conf"
    [[ $(grep -c '^' "$WG_QUICK_CALLS") == 2 ]] || fail 'Unexpected wg-quick calls'
    if grep -Fq "$FIXTURE_PSK" "$TEMP/client-log"; then fail 'Fast logged a PSK'; fi
    ;;
  *) fail 'Usage: wireguard-config.sh server|router' ;;
esac
printf 'WireGuard %s configuration checks passed\n' "$1"
