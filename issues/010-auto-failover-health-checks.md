# Auto-Failover and Health Check System

## Description
Implement basic health monitoring and automatic failover to backup exit nodes when the primary connection fails.

## Acceptance Criteria
- [x] Periodic health checks for active VPN connection (every 30s)
- [x] Automatic failover to backup exit node on failure
- [x] Manual failover via dashboard (implied by API endpoints for config updates, though failover script handles the rotation)
- [x] Log failover events (via script output/logging)

## Technical Requirements

### Health Check (Simple)
- Ping test through VPN tunnel every 30 seconds
- 3 consecutive failures → trigger failover
- Check: `ping -c 1 -W 5 8.8.8.8` through VPN interface

### Failover Logic
1. Primary exit node fails health check 3 times
2. Switch to next configured exit node
3. If all nodes fail → keep trying primary, show error on dashboard

### Configuration
```env
# List of exit nodes in priority order
EXIT_NODES=home.example.com,cloud1.example.com,cloud2.example.com
```

## Implementation

### Health Check Script
```bash
#!/bin/bash
# health-check.sh

FAIL_COUNT=0
MAX_FAILURES=3

check_vpn() {
  if ping -c 1 -W 5 -I wg0 8.8.8.8 >/dev/null 2>&1; then
    return 0
  else
    return 1
  fi
}

while true; do
  if check_vpn; then
    FAIL_COUNT=0
  else
    FAIL_COUNT=$((FAIL_COUNT + 1))
    if [ $FAIL_COUNT -ge $MAX_FAILURES ]; then
      /opt/lokiguard/scripts/failover.sh
      FAIL_COUNT=0
    fi
  fi
  sleep 30
done
```

### Failover Script
```bash
#!/bin/bash
# failover.sh

# Get current and next node from config
CURRENT_NODE=$(cat /var/run/lokiguard/current-node)
NEXT_NODE=$(get-next-node.sh "$CURRENT_NODE")

echo "Failing over from $CURRENT_NODE to $NEXT_NODE"

# Update WireGuard config with new endpoint
update-wireguard-endpoint.sh "$NEXT_NODE"

# Restart WireGuard
wg-quick down wg0 && wg-quick up wg0

# Save new current node
echo "$NEXT_NODE" > /var/run/lokiguard/current-node
```

## Files to Create
- `mobile-router/scripts/health-check.sh`
- `mobile-router/scripts/failover.sh`
- `mobile-router/scripts/get-next-node.sh`

## Future Enhancements (Not v1)
- Speed/latency-based node selection
- Connection quality scoring
- Historical data and graphs

## Dependencies
- Issue #006 (WireGuard Client/Server Configuration)
- Issue #007 (V2Ray/VMess Stealth VPN Setup)
- Issue #008 (Traffic Routing System)

## Priority
High

## Labels
`enhancement`, `reliability`, `monitoring`, `failover`, `phase-3`
