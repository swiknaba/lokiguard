# Captive Portal Detection

## Description
Detect captive portals on hotel/public WiFi and notify users to complete authentication before VPN can connect.

## Acceptance Criteria
- [ ] Detect captive portal on upstream connection
- [ ] Show notification on dashboard when portal detected
- [ ] Provide instructions to complete portal login
- [ ] Re-check connectivity after user indicates login complete

## Technical Requirements

### Detection Method
1. Try to fetch `http://captive.apple.com/hotspot-detect.html`
2. If response is not "Success" or redirected → captive portal detected
3. Show portal URL to user

### User Flow
1. User connects mobile router to hotel WiFi
2. LokiGuard detects captive portal
3. Dashboard shows: "Hotel login required"
4. User opens portal URL on their device browser
5. User completes login, clicks "I've logged in" on dashboard
6. LokiGuard re-checks connectivity
7. VPN tunnel established

## Implementation

### Detection Script
```bash
#!/bin/bash
# detect-captive-portal.sh

RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://captive.apple.com/hotspot-detect.html 2>/dev/null)

if [ "$RESPONSE" = "200" ]; then
  BODY=$(curl -s http://captive.apple.com/hotspot-detect.html)
  if echo "$BODY" | grep -q "Success"; then
    echo "CONNECTED"
  else
    echo "CAPTIVE_PORTAL"
  fi
elif [ "$RESPONSE" = "302" ] || [ "$RESPONSE" = "307" ]; then
  echo "CAPTIVE_PORTAL"
else
  echo "NO_INTERNET"
fi
```

### Dashboard Integration
- Status endpoint returns `captive_portal_detected: true/false`
- Show message: "Complete hotel/public WiFi login"
- Button: "I've completed login" → triggers re-check
- Simple instructions: "Open browser on any device and complete login"

## Files to Create
- `mobile-router/scripts/detect-captive-portal.sh`
- Add captive portal status to dashboard API

## Future Enhancements (Not v1)
- Proxy captive portal content through dashboard
- Auto-detect portal completion
- Store portal credentials

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)

## Priority
Medium

## Labels
`enhancement`, `networking`, `user-experience`, `phase-3`
