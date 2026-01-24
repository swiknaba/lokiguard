# Exit Node API Endpoints

## Description
Implement a Ruby API controller for exit nodes with health checks, key exchange, and node information endpoints using the Kirei framework with Sorbet type checking.

## Acceptance Criteria
- [x] Create Ruby application using Kirei framework
- [x] Implement `/healthz` endpoint returning 200 OK
- [x] Implement `/public-key` endpoint serving WireGuard public key
- [x] Implement `/node-info` endpoint with node metadata
- [x] Add Sorbet type checking (`# typed: strict`)
- [x] Use Kirei's built-in logging and metrics
- [x] Support environment variable configuration

## API Specifications

### GET /healthz
- **Response**: 200 OK
- **Body**: Version string (e.g., "0.1.0" or "unknown")
- **Purpose**: Health check for mobile router polling

### GET /public-key
- **Response**: JSON with WireGuard public key
```json
{
  "public_key": "base64-encoded-key",
  "endpoint": "ip:port"
}
```

### GET /node-info
- **Response**: JSON with node metadata
```json
{
  "name": "home-node",
  "location": "DE",
  "protocols": ["wireguard", "v2ray"]
}
```

## Technical Requirements
- Ruby 3+ with Kirei framework
- Sorbet type checking (`# typed: strict`)
- All strings double-quoted
- Service objects with `.call` class methods
- Return `Kirei::Services::Result` objects
- Use Kirei's built-in logging (writes to file)
- Environment-based configuration

## Example Service
```ruby
# typed: strict
# frozen_string_literal: true

class PublicKeyService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    public_key = File.read("/data/wireguard/publickey").strip
    endpoint = "#{ENV.fetch("NODE_IP")}:#{ENV.fetch("WIREGUARD_PORT", "51820")}"

    Kirei::Services::Result.success(
      data: { public_key: public_key, endpoint: endpoint }
    )
  rescue Errno::ENOENT => e
    Kirei::Services::Result.failure(error: "Public key not found")
  end
end
```

## Files to Create
- `exit-node/api-controller/Gemfile`
- `exit-node/api-controller/app.rb`
- `exit-node/api-controller/config.ru`
- `exit-node/api-controller/services/public_key_service.rb`
- `exit-node/api-controller/services/node_info_service.rb`

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)

## Priority
High

## Labels
`enhancement`, `ruby`, `api`, `phase-1`
