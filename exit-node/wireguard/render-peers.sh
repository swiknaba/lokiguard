#!/bin/bash
set +x
set -euo pipefail

# Prints a [Peer] section with its PSK for each registered peer. Fails if any record or PSK file is invalid.
# Usage: render-peers.sh [--check] PEERS_DIR PSK_DIR. With --check, it only validates and prints nothing.
if [[ ${1:-} == --check ]]; then
    shift
    exec > /dev/null
fi
PEERS_DIR=$1 PSK_DIR=$2
registry="$PEERS_DIR/wireguard-peers.txt"

fail() { echo "$*" >&2; exit 1; }
valid_key() { [[ $1 =~ ^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$ && ! $1 =~ ^A{43}=$ ]]; }
valid_ipv4() {
    local octet
    [[ $1 =~ ^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$ ]] || return 1
    for octet in ${1//./ }; do
        (( octet <= 255 )) || return 1
    done
}

# Only an absent registry means "no peers". Reject a directory or a symlink.
[[ -e $registry || -L $registry ]] || exit 0
[[ -f $registry && ! -L $registry ]] || fail "Invalid WireGuard peer registry"

declare -A keys=() addresses=()
number=0
while IFS= read -r line || [[ -n $line ]]; do
    number=$((number + 1))
    [[ $line =~ ^([^:]+):([^:]+)$ ]] || fail "Invalid WireGuard peer record on line $number"
    key=${BASH_REMATCH[1]} ip=${BASH_REMATCH[2]}
    valid_key "$key" && valid_ipv4 "$ip" || fail "Invalid WireGuard peer record on line $number"
    [[ ! ${keys[$key]+saved} && ! ${addresses[$ip]+saved} ]] || fail "Duplicate WireGuard peer record on line $number"
    keys[$key]=1 addresses[$ip]=1

    key_id=$(printf '%s' "$key" | sha256sum | cut -d' ' -f1)
    psk_file="$PSK_DIR/$key_id.presharedkey"
    if [[ ! -f $psk_file || -L $psk_file || ! -O $psk_file || $(stat -c '%a:%s' "$psk_file") != 600:45 ]] ||
        ! IFS= read -r psk < "$psk_file" || ! valid_key "$psk"; then
        fail "Invalid or missing WireGuard PSK file for the peer on line $number"
    fi
    printf '\n[Peer]\nPublicKey = %s\nAllowedIPs = %s/32\nPresharedKey = %s\n' "$key" "$ip" "$psk"
done < "$registry"
