#!/bin/bash
# Network diagnostics for LokiGuard
# Usage: speedtest.sh [raw|vpn|latency|dns|all]
# Output: JSON object with results

set +e # Don't exit on errors — we want partial results

TYPE="${1:-all}"
CURRENT_MODE=$(cat /var/run/lokiguard/current-mode 2>/dev/null || echo "off")
EXIT_NODE_IP=$(cat /var/run/lokiguard/resolved-ip 2>/dev/null | cut -d: -f1)
DOWNLOAD_URL="https://speed.cloudflare.com/__down?bytes=10000000"
TIMEOUT=15

# WiFi signal strength (always included)
wifi_signal() {
    local signal
    signal=$(iw wlan0 link 2>/dev/null | grep signal | awk '{print $2}')
    echo "${signal:-unknown}"
}

# Raw WiFi speed (bypasses VPN, goes directly through wlan0)
test_raw() {
    local result
    result=$(curl --interface wlan0 \
        --connect-timeout "$TIMEOUT" \
        --max-time "$TIMEOUT" \
        -o /dev/null -s -w '%{speed_download} %{time_total} %{time_connect} %{time_namelookup}' \
        "$DOWNLOAD_URL" 2>/dev/null)

    local speed_bps time_total time_connect time_dns
    speed_bps=$(echo "$result" | awk '{print $1}')
    time_total=$(echo "$result" | awk '{print $2}')
    time_connect=$(echo "$result" | awk '{print $3}')
    time_dns=$(echo "$result" | awk '{print $4}')

    # Convert bytes/s to Mbps
    local speed_mbps
    speed_mbps=$(echo "$speed_bps" | awk '{printf "%.2f", $1 * 8 / 1000000}')

    echo "{\"download_mbps\":${speed_mbps},\"time_total\":${time_total},\"time_connect\":${time_connect},\"time_dns\":${time_dns}}"
}

# VPN tunnel speed (through active VPN)
test_vpn() {
    local result

    if [ "$CURRENT_MODE" = "stealth" ]; then
        # V2Ray: use SOCKS5 proxy
        result=$(curl --socks5-hostname 127.0.0.1:10808 \
            --connect-timeout "$TIMEOUT" \
            --max-time "$TIMEOUT" \
            -o /dev/null -s -w '%{speed_download} %{time_total} %{time_connect} %{time_namelookup}' \
            "$DOWNLOAD_URL" 2>/dev/null)
    elif [ "$CURRENT_MODE" = "fast" ]; then
        # WireGuard: traffic naturally goes through wg0
        result=$(curl \
            --connect-timeout "$TIMEOUT" \
            --max-time "$TIMEOUT" \
            -o /dev/null -s -w '%{speed_download} %{time_total} %{time_connect} %{time_namelookup}' \
            "$DOWNLOAD_URL" 2>/dev/null)
    else
        echo "{\"download_mbps\":0,\"error\":\"no_vpn_active\"}"
        return
    fi

    local speed_bps time_total time_connect time_dns
    speed_bps=$(echo "$result" | awk '{print $1}')
    time_total=$(echo "$result" | awk '{print $2}')
    time_connect=$(echo "$result" | awk '{print $3}')
    time_dns=$(echo "$result" | awk '{print $4}')

    local speed_mbps
    speed_mbps=$(echo "$speed_bps" | awk '{printf "%.2f", $1 * 8 / 1000000}')

    echo "{\"download_mbps\":${speed_mbps},\"time_total\":${time_total},\"time_connect\":${time_connect},\"time_dns\":${time_dns}}"
}

# Latency to exit node
test_latency() {
    if [ -z "$EXIT_NODE_IP" ]; then
        echo "{\"avg_ms\":null,\"min_ms\":null,\"max_ms\":null,\"packet_loss\":null,\"error\":\"no_exit_node\"}"
        return
    fi

    local ping_output
    ping_output=$(ping -c 5 -W 3 "$EXIT_NODE_IP" 2>&1)

    local packet_loss avg_ms min_ms max_ms
    # BusyBox ping output ends with: "x packets transmitted, y packets received, z% packet loss"
    packet_loss=$(echo "$ping_output" | grep "packet loss" | awk -F', ' '{print $3}' | awk '{print $1}' | sed 's/%//')
    # Parse rtt min/avg/max/mdev line
    local rtt_line
    rtt_line=$(echo "$ping_output" | grep "rtt\|min/avg/max")

    if [ -n "$rtt_line" ]; then
        min_ms=$(echo "$rtt_line" | awk -F'[/ =]' '{print $5}' 2>/dev/null)
        avg_ms=$(echo "$rtt_line" | awk -F'[/ =]' '{print $6}' 2>/dev/null)
        max_ms=$(echo "$rtt_line" | awk -F'[/ =]' '{print $7}' 2>/dev/null)
    fi

    echo "{\"avg_ms\":${avg_ms:-null},\"min_ms\":${min_ms:-null},\"max_ms\":${max_ms:-null},\"packet_loss\":${packet_loss:-null}}"
}

# DNS resolution time
test_dns() {
    local time_dns
    time_dns=$(curl -o /dev/null -s -w '%{time_namelookup}' \
        --connect-timeout 5 --max-time 5 \
        "https://google.com" 2>/dev/null)

    local dns_ms
    dns_ms=$(echo "$time_dns" | awk '{printf "%.1f", $1 * 1000}')

    echo "{\"dns_ms\":${dns_ms}}"
}

# Main: run requested tests
SIGNAL=$(wifi_signal)

case "$TYPE" in
    raw)
        RAW=$(test_raw)
        echo "{\"type\":\"raw\",\"mode\":\"${CURRENT_MODE}\",\"wifi_signal\":\"${SIGNAL}\",\"raw\":${RAW}}"
        ;;
    vpn)
        VPN=$(test_vpn)
        echo "{\"type\":\"vpn\",\"mode\":\"${CURRENT_MODE}\",\"wifi_signal\":\"${SIGNAL}\",\"vpn\":${VPN}}"
        ;;
    latency)
        LAT=$(test_latency)
        echo "{\"type\":\"latency\",\"mode\":\"${CURRENT_MODE}\",\"wifi_signal\":\"${SIGNAL}\",\"latency\":${LAT}}"
        ;;
    dns)
        DNS=$(test_dns)
        echo "{\"type\":\"dns\",\"mode\":\"${CURRENT_MODE}\",\"wifi_signal\":\"${SIGNAL}\",\"dns\":${DNS}}"
        ;;
    all)
        RAW=$(test_raw)
        VPN=$(test_vpn)
        LAT=$(test_latency)
        DNS=$(test_dns)
        echo "{\"type\":\"all\",\"mode\":\"${CURRENT_MODE}\",\"wifi_signal\":\"${SIGNAL}\",\"raw\":${RAW},\"vpn\":${VPN},\"latency\":${LAT},\"dns\":${DNS}}"
        ;;
    *)
        echo "{\"error\":\"unknown test type: ${TYPE}\"}"
        exit 1
        ;;
esac
