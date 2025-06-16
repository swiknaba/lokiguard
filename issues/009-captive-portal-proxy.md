# Captive Portal Proxy Implementation

## Description
Implement captive portal detection and proxy functionality to allow users to complete hotel/public WiFi authentication through the LokiGuard web interface.

## Acceptance Criteria
- [ ] Detect captive portals on upstream connections
- [ ] Proxy captive portal pages through the web dashboard
- [ ] Handle form submissions and redirects
- [ ] Support common captive portal authentication methods
- [ ] Provide user-friendly interface for portal completion
- [ ] Handle HTTPS captive portals with certificate issues
- [ ] Add timeout and retry logic for portal authentication
- [ ] Support multiple captive portal types

## Technical Requirements

### Captive Portal Detection
- Monitor HTTP responses for 3xx redirects
- Detect captive portal indicators (specific headers, URLs)
- Test connectivity with known endpoints
- Identify different captive portal types (redirect, DNS hijack, etc.)

### Proxy Implementation
- Proxy GET/POST requests to captive portal servers
- Handle cookies and session management
- Rewrite URLs and forms in proxied content
- Support both HTTP and HTTPS portals
- Handle certificate validation issues

### User Interface
- Dashboard page for captive portal authentication
- "Complete Hotel Login" button when portal detected
- Embedded browser-like interface for portal interaction
- Progress indicators and status messages
- Error handling and retry mechanisms

## Implementation Strategy

### Detection Logic
```ruby
# typed: strict
# frozen_string_literal: true

class CaptivePortalDetectionService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Test connectivity to known endpoints
    # Check for HTTP redirects
    # Analyze DNS responses
    # Return portal status and URL
  end
end
```

### Proxy Service
```ruby
# typed: strict
# frozen_string_literal: true

class CaptivePortalProxyService
  extend T::Sig

  sig { params(url: String, method: String, params: T::Hash[String, String]).returns(Kirei::Services::Result) }
  def self.call(url:, method:, params:)
    # Proxy request to captive portal
    # Handle authentication flow
    # Return proxied response
  end
end
```

### Detection Methods
1. **HTTP Connectivity Test**: Request to `http://captive.apple.com/hotspot-detect.html`
2. **DNS Hijack Detection**: Resolve known domains and check for unexpected IPs
3. **HTTP Response Analysis**: Check for redirect responses (302, 307)
4. **Portal URL Extraction**: Parse redirect URLs and identify portal endpoints

### Proxy Features
- Content rewriting to fix relative URLs
- Form action URL rewriting for submissions
- Cookie forwarding and management
- JavaScript and CSS proxying
- Image and asset proxying
- SSL certificate bypass for portal access

## Dashboard Integration

### New Routes
- `GET /captive-portal` - Show portal authentication page
- `POST /captive-portal/proxy` - Proxy requests to portal
- `GET /captive-portal/status` - Check portal authentication status
- `POST /captive-portal/complete` - Mark authentication as complete

### User Flow
1. User connects to hotel WiFi
2. LokiGuard detects captive portal
3. Dashboard shows "Complete Hotel Login" button
4. User clicks button → opens portal proxy page
5. User completes authentication through proxy
6. LokiGuard verifies internet connectivity
7. VPN tunnel is established

## Files to Create
- `mobile-router/web-dashboard/services/captive_portal_detection_service.rb`
- `mobile-router/web-dashboard/services/captive_portal_proxy_service.rb`
- `mobile-router/web-dashboard/views/captive_portal.erb`
- `mobile-router/web-dashboard/public/captive-portal.js`
- `mobile-router/scripts/captive-portal-check.sh`
- `mobile-router/config/captive-portal/test-endpoints.txt`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)

## Priority
Medium

## Labels
`enhancement`, `networking`, `web`, `user-experience`, `phase-3`
