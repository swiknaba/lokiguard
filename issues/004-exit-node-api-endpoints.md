# Exit Node API Endpoints

## Description
Implement Ruby API controller for exit nodes with health checks, key exchange, and node information endpoints using the Kirei framework.

## Acceptance Criteria
- [ ] Create Ruby application using Kirei framework
- [ ] Implement `/healthz` endpoint returning 204 No Content
- [ ] Implement `/public-key` endpoint serving WireGuard public key
- [ ] Implement `/node-info` endpoint with node metadata
- [ ] Add proper error handling and logging
- [ ] Support environment variable configuration
- [ ] Add Sorbet type checking
- [ ] Create comprehensive tests

## API Specifications

### GET /healthz
- **Response**: 204 No Content
- **Purpose**: Health check for mobile router polling

### GET /public-key
- **Response**: JSON with WireGuard public key and endpoint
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
  "location": "US",
  "protocols": ["wireguard", "v2ray"],
  "version": "1.0.0"
}
```

## Technical Requirements
- Ruby 3+ with Kirei framework
- Sorbet type checking (`# typed: strict`)
- All strings double-quoted
- Service objects with `.call` class methods
- Return `Kirei::Services::Result` objects
- Environment-based configuration
- Comprehensive error handling

## Files to Create
- `exit-node/api-controller/Gemfile` (with Kirei, Sorbet)
- `exit-node/api-controller/app.rb` (main Sinatra/Rails app)
- `exit-node/api-controller/services/health_check_service.rb`
- `exit-node/api-controller/services/key_service.rb`
- `exit-node/api-controller/services/node_info_service.rb`
- `exit-node/api-controller/config.ru` (Rack config)

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)

## Priority
High

## Labels
`enhancement`, `ruby`, `api`, `phase-1`
