# Captive Portal Handling

## Description
Handle captive portals on hotel/public WiFi networks to allow users to complete authentication before VPN can be established.

## The Problem

### Network Setup
```
[Your Phone/Laptop]
      ↓ connects to
[Raspberry Pi wlan1: "LokiGuard-WiFi" - 192.168.4.1]
      ↓ Pi connects upstream via
[Raspberry Pi wlan0: Hotel WiFi (has captive portal)]
      ↓
[Hotel Network / Internet]
```

### Challenge
- Hotel WiFi requires browser-based login (captive portal)
- Raspberry Pi is headless - no screen, no browser
- Your phone is connected to Pi's network, NOT directly to hotel WiFi
- VPN cannot connect until hotel WiFi is authenticated

## Solution: "Portal Mode" with Direct NAT Passthrough

The key insight from commercial travel routers (GL.iNet, etc.): **temporarily allow direct NAT passthrough** before VPN is enabled, so your phone/laptop can interact with the captive portal.

### How It Works

1. **Detection**: Pi detects captive portal on upstream `wlan0`
2. **Portal Mode**: Pi enables direct NAT (no VPN) and shows notification
3. **User Action**: User opens any HTTP URL (like `http://neverssl.com`) in their phone browser
4. **Redirect**: Hotel captive portal intercepts and shows login page
5. **Authentication**: User completes login in their phone browser
6. **Verification**: Pi re-checks connectivity, confirms internet works
7. **VPN Mode**: Pi enables VPN tunnel, disables direct NAT

### User Flow
```
1. Connect phone to "LokiGuard-WiFi"
2. Open LokiGuard dashboard (192.168.4.1:8080)
3. Dashboard shows: "Hotel login required - Portal Mode active"
4. Open new browser tab → go to http://neverssl.com
5. Hotel captive portal appears → complete login
6. Return to dashboard → click "I've logged in"
7. Dashboard shows: "VPN Connected" ✓
```

## Acceptance Criteria
- [x] Detect captive portal on upstream connection
- [x] Implement "Portal Mode" (direct NAT without VPN)
- [ ] Show clear instructions on dashboard
- [x] Verify internet connectivity after user claims login complete (via API/Service logic)
- [x] Automatically enable VPN after successful verification (via API/Service logic)
- [x] Handle authentication failures gracefully (via API/Service logic)

## Technical Implementation

### Captive Portal Detection
```bash
#!/bin/bash
# detect-captive-portal.sh

# Apple's captive portal detection endpoint
RESPONSE=$(curl -s -m 5 http://captive.apple.com/hotspot-detect.html 2>/dev/null)

if echo "$RESPONSE" | grep -q "Success"; then
  echo "CONNECTED"
else
  # Check if we got a redirect or different content
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -m 5 http://captive.apple.com/hotspot-detect.html 2>/dev/null)
  
  if [ "$HTTP_CODE" = "302" ] || [ "$HTTP_CODE" = "307" ] || [ "$HTTP_CODE" = "200" ]; then
    echo "CAPTIVE_PORTAL"
  else
    echo "NO_INTERNET"
  fi
fi
```

### Portal Mode iptables
```bash
#!/bin/bash
# enable-portal-mode.sh - Direct NAT without VPN (TEMPORARY)

# Clear existing rules
iptables -t nat -F
iptables -F FORWARD

# Enable basic NAT from wlan1 (clients) to wlan0 (hotel wifi)
# This allows client traffic to reach hotel network DIRECTLY
iptables -t nat -A POSTROUTING -o wlan0 -j MASQUERADE
iptables -A FORWARD -i wlan1 -o wlan0 -j ACCEPT
iptables -A FORWARD -i wlan0 -o wlan1 -m state --state ESTABLISHED,RELATED -j ACCEPT

echo "Portal mode enabled - direct NAT active"
```

### Disable Portal Mode (Enable VPN)
```bash
#!/bin/bash
# disable-portal-mode.sh - Switch back to VPN mode

# This is called after captive portal is completed
# Runs the normal VPN setup which will override these rules
/opt/lokiguard/scripts/switch-mode.sh fast  # or stealth
```

### Ruby Service (Kirei)
```ruby
# typed: strict
# frozen_string_literal: true

class CaptivePortalService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.detect
    result = `#{SCRIPTS_PATH}/detect-captive-portal.sh`.strip
    
    case result
    when "CONNECTED"
      Kirei::Services::Result.success(data: { status: "connected", portal_required: false })
    when "CAPTIVE_PORTAL"
      enable_portal_mode
      Kirei::Services::Result.success(data: { status: "portal_required", portal_required: true })
    else
      Kirei::Services::Result.success(data: { status: "no_internet", portal_required: false })
    end
  end

  sig { returns(Kirei::Services::Result) }
  def self.verify_and_enable_vpn
    # Check if internet now works
    result = `#{SCRIPTS_PATH}/detect-captive-portal.sh`.strip
    
    if result == "CONNECTED"
      # Internet works! Enable VPN
      system("#{SCRIPTS_PATH}/switch-mode.sh", current_mode)
      Kirei::Logging.logger.info("Captive portal completed, VPN enabled")
      Kirei::Services::Result.success(data: { status: "vpn_enabled" })
    else
      Kirei::Services::Result.failure(error: "Internet still not available")
    end
  end

  private

  sig { void }
  def self.enable_portal_mode
    system("#{SCRIPTS_PATH}/enable-portal-mode.sh")
    Kirei::Logging.logger.info("Portal mode enabled for captive portal authentication")
  end
end
```

### Dashboard UI

#### Portal Mode View
```html
<!-- When captive portal detected -->
<div class="alert alert-warning">
  <h2>🏨 Hotel Login Required</h2>
  <p>The hotel WiFi requires you to log in before internet access is available.</p>
  
  <h3>Steps:</h3>
  <ol>
    <li>Open a new browser tab</li>
    <li>Go to <a href="http://neverssl.com" target="_blank">http://neverssl.com</a></li>
    <li>Complete the hotel's login page</li>
    <li>Return here and click the button below</li>
  </ol>
  
  <button onclick="verifyLogin()" class="btn btn-primary">
    I've completed the hotel login
  </button>
  
  <p class="warning">
    ⚠️ Your traffic is NOT protected until VPN connects
  </p>
</div>
```

## Security Considerations

- **Portal Mode is insecure**: Traffic is NOT encrypted during captive portal authentication
- Show clear warning to user that they're in Portal Mode
- Automatically timeout Portal Mode after 5 minutes if not completed
- Re-enable kill switch as soon as VPN connects

## Files to Create
- `mobile-router/scripts/detect-captive-portal.sh`
- `mobile-router/scripts/enable-portal-mode.sh`
- `mobile-router/scripts/disable-portal-mode.sh`
- `mobile-router/web-dashboard/services/captive_portal_service.rb`
- Update dashboard views for portal mode

## Alternative Approaches (Not Recommended for v1)

### VNC to Pi Desktop
- Install desktop environment on Pi
- User connects via VNC viewer
- Opens browser on Pi to complete portal
- **Downside**: Complex, requires VNC client on user device

### Proxy Portal Through Dashboard
- Pi fetches captive portal HTML, serves through dashboard
- **Downside**: Very complex, JavaScript/cookies often break

### MAC Address Spoofing
- Clone MAC of authenticated device
- **Downside**: Unreliable, requires existing authenticated device

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)
- Issue #008 (Traffic Routing System)

## Priority
Medium

## Labels
`enhancement`, `networking`, `user-experience`, `phase-3`
