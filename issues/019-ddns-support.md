# Dynamic DNS (DDNS) Support for Home Exit Nodes

## Description
Implement Dynamic DNS support for home exit nodes that have dynamic IP addresses, ensuring the mobile router can always reach the home node even when the ISP changes the IP.

## Acceptance Criteria
- [ ] Support popular DDNS providers (DuckDNS, No-IP, Cloudflare, etc.)
- [ ] Automatic IP update detection and registration
- [ ] Configure DDNS hostname in exit node environment
- [ ] Mobile router resolves DDNS hostname dynamically
- [ ] Handle DNS propagation delays gracefully
- [ ] Support custom domain with Cloudflare API
- [ ] Add health checks that account for DNS changes
- [ ] Document DDNS setup for common providers

## Technical Requirements

### Supported DDNS Providers
1. **DuckDNS** (Free, simple)
2. **No-IP** (Free tier available)
3. **Cloudflare** (For custom domains)
4. **Dynu** (Free)
5. **FreeDNS** (afraid.org)

### DDNS Update Script
```bash
#!/bin/bash
# ddns-update.sh - Update DDNS record with current IP

DDNS_PROVIDER="${DDNS_PROVIDER:-duckdns}"
DDNS_DOMAIN="${DDNS_DOMAIN:-}"
DDNS_TOKEN="${DDNS_TOKEN:-}"

get_current_ip() {
    curl -s https://api.ipify.org || curl -s https://ifconfig.me
}

update_duckdns() {
    local ip=$(get_current_ip)
    curl -s "https://www.duckdns.org/update?domains=${DDNS_DOMAIN}&token=${DDNS_TOKEN}&ip=${ip}"
}

update_cloudflare() {
    local ip=$(get_current_ip)
    # Cloudflare API v4
    curl -s -X PUT "https://api.cloudflare.com/client/v4/zones/${CF_ZONE_ID}/dns_records/${CF_RECORD_ID}" \
        -H "Authorization: Bearer ${DDNS_TOKEN}" \
        -H "Content-Type: application/json" \
        --data "{\"type\":\"A\",\"name\":\"${DDNS_DOMAIN}\",\"content\":\"${ip}\",\"ttl\":120}"
}

case "$DDNS_PROVIDER" in
    duckdns) update_duckdns ;;
    cloudflare) update_cloudflare ;;
    *) echo "Unsupported provider: $DDNS_PROVIDER" ;;
esac
```

### Ruby Service Implementation
```ruby
# typed: strict
# frozen_string_literal: true

class DdnsUpdateService
  extend T::Sig

  PROVIDERS = T.let({
    "duckdns" => DuckDnsProvider,
    "cloudflare" => CloudflareProvider,
    "noip" => NoIpProvider
  }.freeze, T::Hash[String, T.class_of(DdnsProvider)])

  sig { params(provider: String, domain: String, token: String).returns(Kirei::Services::Result) }
  def self.call(provider:, domain:, token:)
    provider_class = PROVIDERS[provider]
    return Kirei::Services::Result.failure(error: "Unknown provider") unless provider_class

    current_ip = get_current_ip
    last_ip = read_last_ip

    if current_ip == last_ip
      return Kirei::Services::Result.success(data: { status: "unchanged", ip: current_ip })
    end

    result = provider_class.update(domain: domain, token: token, ip: current_ip)

    if result.success?
      save_last_ip(current_ip)
      LoggingService.info(message: "DDNS updated", context: { ip: current_ip })
    end

    result
  end

  private

  sig { returns(String) }
  def self.get_current_ip
    `curl -s https://api.ipify.org`.strip
  end
end
```

### Exit Node Environment Variables
```env
# DDNS Configuration
DDNS_ENABLED=true
DDNS_PROVIDER=duckdns
DDNS_DOMAIN=my-home-node
DDNS_TOKEN=your-token-here
DDNS_UPDATE_INTERVAL=300  # Check every 5 minutes

# For Cloudflare
CF_ZONE_ID=zone-id-here
CF_RECORD_ID=record-id-here
```

### Mobile Router Integration
```ruby
# When connecting to exit nodes
class ExitNodeResolver
  sig { params(node_config: T::Hash[String, String]).returns(String) }
  def self.resolve_endpoint(node_config)
    hostname = node_config["hostname"]

    # Resolve hostname to IP
    # Handle both static IPs and DDNS hostnames
    if ip_address?(hostname)
      hostname
    else
      Resolv.getaddress(hostname)
    end
  rescue Resolv::ResolvError => e
    # Cache last known IP and retry
    LoggingService.error(message: "DNS resolution failed", context: { hostname: hostname, error: e.message })
    get_cached_ip(hostname)
  end
end
```

### Cron/Timer for Updates
```bash
# Crontab entry for DDNS updates
*/5 * * * * /opt/lokiguard/scripts/ddns-update.sh >> /var/log/lokiguard/ddns.log 2>&1
```

## Files to Create
- `exit-node/scripts/ddns-update.sh`
- `exit-node/api-controller/services/ddns_update_service.rb`
- `exit-node/api-controller/services/providers/duckdns_provider.rb`
- `exit-node/api-controller/services/providers/cloudflare_provider.rb`
- `mobile-router/web-dashboard/services/exit_node_resolver.rb`
- `docs/ddns-setup.md`

## Configuration Examples

### DuckDNS Setup
1. Create account at duckdns.org
2. Create subdomain (e.g., `my-lokiguard.duckdns.org`)
3. Copy token from account page
4. Configure in `.env`:
   ```
   DDNS_PROVIDER=duckdns
   DDNS_DOMAIN=my-lokiguard
   DDNS_TOKEN=abc123-your-token
   ```

### Cloudflare Setup (Custom Domain)
1. Add domain to Cloudflare
2. Create A record for subdomain
3. Get Zone ID and Record ID from API
4. Create API token with DNS edit permissions
5. Configure in `.env`

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #004 (Exit Node API Endpoints)

## Priority
Medium (Critical for home nodes with dynamic IPs)

## Labels
`networking`, `dns`, `infrastructure`, `phase-2`
