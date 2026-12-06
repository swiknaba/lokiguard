#!/bin/bash
set +x
set -euo pipefail
umask 077

CONFIG_DIR=${WIREGUARD_CONFIG_DIR:-/etc/wireguard}
WG_CONFIG="$CONFIG_DIR/wg0.conf"
WG_TEMPLATE=${WIREGUARD_TEMPLATE:-/etc/lokiguard/config/wireguard/wg-fast.conf.template}
KEY_DIR=${WIREGUARD_DATA_DIR:-/data/wireguard}
RUN_DIR=${LOKIGUARD_RUN_DIR:-/var/run/lokiguard}
# switch-mode.sh sets the URL for the selected exit node.
API_URL=${EXIT_NODE_API_URL:?Missing exit node API URL}

fail() { echo "$*" >&2; exit 1; }

CURL_RESOLVE=()
if [[ -s $RUN_DIR/resolved-ip ]]; then
    RESOLVED_IP=$(cat "$RUN_DIR/resolved-ip")
    HOST_PORT=$(echo "$API_URL" | sed -E 's|^https?://||' | cut -d/ -f1)
    HOSTNAME=$(echo "$HOST_PORT" | cut -d: -f1)
    PORT=$(echo "$HOST_PORT" | cut -s -d: -f2)
    if [[ -z $PORT ]]; then
        if [[ $API_URL == https://* ]]; then PORT=443; else PORT=80; fi
    fi
    CURL_RESOLVE=(--resolve "$HOSTNAME:$PORT:$RESOLVED_IP")
fi

request() {
    curl -s --fail --connect-timeout 5 --max-time 15 "${CURL_RESOLVE[@]}" "$@"
}

echo '=== LokiGuard Mobile Router: WireGuard Client Setup ==='
mkdir -p "$KEY_DIR"

if [[ ! -f $KEY_DIR/privatekey ]]; then
    (
        temp_key=$(mktemp "$KEY_DIR/.privatekey.XXXXXX")
        trap 'rm -f "$temp_key"' EXIT
        wg genkey > "$temp_key"
        # A concurrent start must keep the key the first process installed.
        ln "$temp_key" "$KEY_DIR/privatekey" 2>/dev/null || [[ -f $KEY_DIR/privatekey ]]
    )
fi
CLIENT_PUBLIC_KEY=$(wg pubkey < "$KEY_DIR/privatekey" 2>/dev/null) || fail 'Invalid WireGuard client private key'
printf '%s\n' "$CLIENT_PUBLIC_KEY" > "$KEY_DIR/publickey"
echo "Client Public Key: $CLIENT_PUBLIC_KEY"

SERVER_INFO=""
for (( attempt=1; attempt<=10; attempt++ )); do
    if SERVER_INFO=$(request "$API_URL/api/public-key") && [[ -n $SERVER_INFO ]]; then break; fi
    [[ $attempt -lt 10 ]] || fail 'Could not fetch WireGuard server information'
    sleep 2
done

if ! SERVER_SETTINGS=$(ruby -rjson -e '
    info = JSON.parse(STDIN.read)
    key, endpoint = info.values_at("public_key", "endpoint")
    abort unless key.is_a?(String) && key.match?(%r{\A[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=\z}) && !key.match?(/\AA{43}=\z/)
    abort unless endpoint.is_a?(String) && endpoint.match?(/\A[A-Za-z0-9._-]+:[0-9]{1,5}\z/)
    abort unless (1..65535).cover?(endpoint.rpartition(":").last.to_i)
    puts "#{key} #{endpoint}"
' 2>/dev/null <<< "$SERVER_INFO"); then
    fail 'Invalid WireGuard server information'
fi
read -r SERVER_PUBLIC_KEY SERVER_ENDPOINT <<< "$SERVER_SETTINGS"

if ! REGISTER_RESPONSE=$(request -H 'Content-Type: application/json' \
    -d "{\"public_key\":\"$CLIENT_PUBLIC_KEY\"}" "$API_URL/api/register-peer"); then
    fail 'WireGuard peer registration failed. Ask the operator to register this router.'
fi
if ! WG_CLIENT_IP=$(ruby -rjson -ripaddr -e '
    ip = JSON.parse(STDIN.read)["assigned_ip"]
    abort unless ip.is_a?(String)
    address = IPAddr.new(ip)
    abort unless address.ipv4? && address.to_s == ip
    puts ip
' 2>/dev/null <<< "$REGISTER_RESPONSE"); then
    fail 'WireGuard registration did not return a valid assigned address'
fi

if ! PRESHARED_KEY=$(ruby -rdigest -e '
    root, server = ARGV
    path = File.join(root, "preshared-keys", "#{Digest::SHA256.hexdigest(server)}.presharedkey")
    stat = File.lstat(path)
    abort unless stat.file? && stat.uid == Process.euid && (stat.mode & 07777) == 0600 && stat.size == 45
    key = File.binread(path, 46)
    abort unless key.match?(%r{\A[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=\n\z}) && !key.match?(/\AA{43}=/)
    print key
' "$KEY_DIR" "$SERVER_PUBLIC_KEY" 2>/dev/null); then
    fail 'Invalid or missing WireGuard PSK file for this exit node'
fi

# Resolve endpoint hostnames to IPv4 as required by the Fast mode setup.
HOSTNAME=${SERVER_ENDPOINT%:*}
PORT=${SERVER_ENDPOINT##*:}
if [[ $HOSTNAME =~ [a-zA-Z] ]]; then
    RESOLVED=$(getent hosts "$HOSTNAME" 2>/dev/null | awk '$1 ~ /^[0-9.]+$/ { if (!found++) print $1 }' || true)
    if [[ -n $RESOLVED ]]; then
        SERVER_ENDPOINT="$RESOLVED:$PORT"
    fi
fi

# Render privately and install the complete file in one step.
grep -Fxq 'PresharedKey = ${PRESHARED_KEY}' "$WG_TEMPLATE" || fail 'WireGuard router template does not support PSKs'
TEMP_CONFIG=$(mktemp "$CONFIG_DIR/.wg0.XXXXXX")
trap 'rm -f "$TEMP_CONFIG"' EXIT
PRIVATE_KEY=$(cat "$KEY_DIR/privatekey") PRESHARED_KEY="$PRESHARED_KEY" WG_CLIENT_IP="$WG_CLIENT_IP" \
    SERVER_PUBLIC_KEY="$SERVER_PUBLIC_KEY" SERVER_ENDPOINT="$SERVER_ENDPOINT" \
    envsubst '${PRIVATE_KEY} ${PRESHARED_KEY} ${WG_CLIENT_IP} ${SERVER_PUBLIC_KEY} ${SERVER_ENDPOINT}' \
    < "$WG_TEMPLATE" > "$TEMP_CONFIG"
unset PRESHARED_KEY

NODE_INFO_JSON=$(request "$API_URL/api/node-info" || echo '{}')
NODE_NAME=$(echo "$NODE_INFO_JSON" | ruby -rjson -e 'puts JSON.parse(STDIN.read).fetch("name", "Unknown") rescue puts "Unknown"')
NODE_LOCATION=$(echo "$NODE_INFO_JSON" | ruby -rjson -e 'puts JSON.parse(STDIN.read).fetch("location", "?") rescue puts "?"')

# switch-mode.sh removes any existing wg0 before it runs this script.
mv "$TEMP_CONFIG" "$WG_CONFIG"
wg-quick up "$WG_CONFIG" >/dev/null 2>&1 || fail 'Could not start WireGuard. Check the router configuration locally.'

mkdir -p "$RUN_DIR"
printf '%s (%s)\n' "$NODE_NAME" "$NODE_LOCATION" > "$RUN_DIR/current-node"
echo 'WireGuard client setup complete.'
