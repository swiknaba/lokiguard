#!/bin/bash
# Find LokiGuard Raspberry Pi IP on the local network

if [[ "$OSTYPE" == "darwin"* ]]; then
    NC_TIMEOUT_FLAG="-G 1"
else
    NC_TIMEOUT_FLAG="-w 1"
fi

echo "🔍 Locating LokiGuard Raspberry Pi on local subnets..."

# Extract subnets from active network interfaces (bypasses VPN routing)
# Using 'broadcast' ensures we only get physical/local networks like en0
MY_IPS=$(ifconfig | awk '/inet .* broadcast/ {print $2}')
if [ -z "$MY_IPS" ]; then
    echo "❌ Could not detect any active local network subnets."
    exit 1
fi

# 1. ARP Check (Fastest) - Check arp cache across all interfaces
PI_IPS=$(arp -a | grep -iE 'b8:27:eb|dc:a6:32|e4:5f:01|d8:3a:dd' | awk '{print $2}' | tr -d '()')
for ip in $PI_IPS; do
    # Verify it doesn't match our own IPs
    if ! echo "$MY_IPS" | grep -q "$ip"; then
        if nc $NC_TIMEOUT_FLAG -z "$ip" 22 2>/dev/null; then
            echo ""
            echo "✅ LokiGuard found at: $ip (identified via Raspberry Pi MAC address)"
            exit 0
        fi
    fi
done

# 2. Subnet Port 22 Scan & SSH verification (Fallback)
echo "Checking active SSH ports on local subnets. This takes ~3 seconds..."
TMP_FILE=$(mktemp)

for my_ip in $MY_IPS; do
    SUBNET=$(echo "$my_ip" | cut -d. -f1-3)
    echo "  > Scanning $SUBNET.0/24..."
    
    for i in {1..254}; do
        ip="$SUBNET.$i"
        if [ "$ip" = "$my_ip" ]; then continue; fi

        (
            if nc $NC_TIMEOUT_FLAG -z "$ip" 22 2>/dev/null; then
                # Verify if it's the right device by attempting an SSH connection looking for hostname
                if ssh -q -o BatchMode=yes -o ConnectTimeout=2 -o StrictHostKeyChecking=no -i ~/.ssh/lokiguard admin@"$ip" "uname -n | grep -q lokiguard" 2>/dev/null; then
                    echo "$ip" > "$TMP_FILE"
                fi
            fi
        ) &
    done
done

wait

FOUND_IP=$(cat "$TMP_FILE" 2>/dev/null | head -n 1)
rm -f "$TMP_FILE"

if [ -n "$FOUND_IP" ]; then
    echo ""
    echo "✅ LokiGuard found at: $FOUND_IP"
    exit 0
else
    echo ""
    echo "❌ Could not find LokiGuard on the network."
    echo "Ensure you are connected to the same WiFi as the Pi (e.g. hotel WiFi),"
    echo "and that the Raspberry Pi has fully booted up."
    exit 1
fi
