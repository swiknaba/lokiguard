# Automated Integration Testing System

## Description
Create an automated integration testing system that launches one exit node and one mobile router (client) to test the complete LokiGuard system end-to-end, including VPN tunnel establishment, API communication, and failover scenarios.

## Acceptance Criteria
- [ ] Create Docker Compose setup for complete test environment
- [ ] Implement automated test scripts for system verification
- [ ] Test WireGuard tunnel establishment and data flow
- [ ] Test V2Ray tunnel establishment and data flow
- [ ] Verify API communication between components
- [ ] Test automatic failover scenarios
- [ ] Validate security features (kill switch, DNS leak prevention)
- [ ] Create CI/CD pipeline integration
- [ ] Generate test reports and coverage metrics

## Technical Requirements

### Test Environment Architecture
```
[Test Runner]
     ↓
[Docker Network: lokiguard-test]
     ├── [Exit Node Container]
     │   ├── WireGuard Server (51820)
     │   ├── V2Ray Server (443, 8443)
     │   └── API Controller (8080)
     └── [Mobile Router Container]
         ├── WireGuard Client
         ├── V2Ray Client
         ├── Web Dashboard (8080)
         └── Test WiFi Interface (simulated)
```

### Test Categories
1. **Basic Connectivity**: Container startup and API health checks
2. **VPN Tunnels**: WireGuard and V2Ray tunnel establishment
3. **Data Flow**: Traffic routing through tunnels
4. **API Integration**: Communication between components
5. **Failover**: Automatic switching between nodes/modes
6. **Security**: Kill switch and DNS leak prevention
7. **Web Dashboard**: UI functionality and WebSocket updates

## Implementation Details

### Test Docker Compose
```yaml
# docker-compose.test.yml
version: '3.8'

networks:
  lokiguard-test:
    driver: bridge
    ipam:
      config:
        - subnet: 172.20.0.0/16

services:
  # Exit Node for testing
  exit-node:
    build: ../exit-node
    container_name: lokiguard-exit-node-test
    networks:
      lokiguard-test:
        ipv4_address: 172.20.0.10
    environment:
      - NODE_NAME=test-exit-node
      - NODE_LOCATION=TEST
      - WIREGUARD_PORT=51820
      - V2RAY_PORT=443
      - V2RAY_UDP_PORT=8443
    ports:
      - "51820:51820/udp"  # WireGuard
      - "8443:443/tcp"     # V2Ray TLS
      - "8444:8443/udp"    # V2Ray UDP
      - "8081:8080/tcp"    # API
    volumes:
      - ./test-data/exit-node:/data
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/healthz"]
      interval: 10s
      timeout: 5s
      retries: 3

  # Mobile Router for testing
  mobile-router:
    build: ../mobile-router
    container_name: lokiguard-mobile-router-test
    networks:
      lokiguard-test:
        ipv4_address: 172.20.0.20
    environment:
      - EXIT_NODES=http://172.20.0.10:8080
      - WIFI_SSID=LokiGuard-Test
      - DASHBOARD_PASSWORD=testpass123
      - TEST_MODE=true
    ports:
      - "8082:8080/tcp"    # Web Dashboard
    volumes:
      - ./test-data/mobile-router:/data
    depends_on:
      exit-node:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/healthz"]
      interval: 10s
      timeout: 5s
      retries: 3

  # Test runner container
  test-runner:
    build: ./test-runner
    container_name: lokiguard-test-runner
    networks:
      lokiguard-test:
        ipv4_address: 172.20.0.30
    volumes:
      - ./test-results:/results
      - /var/run/docker.sock:/var/run/docker.sock
    depends_on:
      - exit-node
      - mobile-router
    command: ["./run-tests.sh"]
```

### Test Runner Implementation
```ruby
#!/usr/bin/env ruby
# typed: strict
# frozen_string_literal: true

# test-runner/run_integration_tests.rb

require "json"
require "net/http"
require "socket"
require "timeout"

class IntegrationTestRunner
  extend T::Sig

  EXIT_NODE_API = "http://172.20.0.10:8080"
  MOBILE_ROUTER_API = "http://172.20.0.20:8080"

  sig { void }
  def self.run_all_tests
    puts "🚀 Starting LokiGuard Integration Tests"

    test_results = {
      basic_connectivity: test_basic_connectivity,
      api_communication: test_api_communication,
      wireguard_tunnel: test_wireguard_tunnel,
      v2ray_tunnel: test_v2ray_tunnel,
      mode_switching: test_mode_switching,
      failover: test_failover,
      security: test_security_features,
      web_dashboard: test_web_dashboard
    }

    # Generate test report
    generate_report(test_results)

    # Exit with appropriate code
    all_passed = test_results.values.all? { |result| result[:passed] }
    exit(all_passed ? 0 : 1)
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.test_basic_connectivity
    puts "\n🔍 Testing Basic Connectivity..."

    tests = {}

    # Test exit node health
    tests[:exit_node_health] = test_http_endpoint("#{EXIT_NODE_API}/healthz", expected_status: 204)

    # Test mobile router health
    tests[:mobile_router_health] = test_http_endpoint("#{MOBILE_ROUTER_API}/healthz", expected_status: 204)

    # Test network connectivity between containers
    tests[:network_connectivity] = test_network_connectivity("172.20.0.10", 8080)

    passed = tests.values.all?

    {
      passed: passed,
      details: tests,
      message: passed ? "✅ Basic connectivity tests passed" : "❌ Basic connectivity tests failed"
    }
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.test_api_communication
    puts "\n🔍 Testing API Communication..."

    tests = {}

    # Test exit node public key endpoint
    tests[:public_key_endpoint] = test_json_endpoint("#{EXIT_NODE_API}/public-key",
                                                   required_fields: ["public_key", "endpoint"])

    # Test node info endpoint
    tests[:node_info_endpoint] = test_json_endpoint("#{EXIT_NODE_API}/node-info",
                                                  required_fields: ["name", "location", "protocols"])

    # Test mobile router status endpoint
    tests[:mobile_router_status] = test_json_endpoint("#{MOBILE_ROUTER_API}/api/status",
                                                    required_fields: ["vpn_mode", "connection_status"])

    passed = tests.values.all?

    {
      passed: passed,
      details: tests,
      message: passed ? "✅ API communication tests passed" : "❌ API communication tests failed"
    }
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.test_wireguard_tunnel
    puts "\n🔍 Testing WireGuard Tunnel..."

    tests = {}

    # Switch to Fast mode (WireGuard)
    tests[:switch_to_fast_mode] = test_mode_switch("fast")

    # Wait for tunnel establishment
    sleep(10)

    # Test tunnel connectivity
    tests[:tunnel_connectivity] = test_vpn_connectivity("wireguard")

    # Test data flow through tunnel
    tests[:data_flow] = test_data_flow_through_tunnel("wireguard")

    passed = tests.values.all?

    {
      passed: passed,
      details: tests,
      message: passed ? "✅ WireGuard tunnel tests passed" : "❌ WireGuard tunnel tests failed"
    }
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.test_v2ray_tunnel
    puts "\n🔍 Testing V2Ray Tunnel..."

    tests = {}

    # Switch to Stealth mode (V2Ray)
    tests[:switch_to_stealth_mode] = test_mode_switch("stealth")

    # Wait for tunnel establishment
    sleep(15) # V2Ray takes longer to establish

    # Test tunnel connectivity
    tests[:tunnel_connectivity] = test_vpn_connectivity("v2ray")

    # Test data flow through tunnel
    tests[:data_flow] = test_data_flow_through_tunnel("v2ray")

    passed = tests.values.all?

    {
      passed: passed,
      details: tests,
      message: passed ? "✅ V2Ray tunnel tests passed" : "❌ V2Ray tunnel tests failed"
    }
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.test_security_features
    puts "\n🔍 Testing Security Features..."

    tests = {}

    # Test DNS leak prevention
    tests[:dns_leak_prevention] = test_dns_leak_prevention

    # Test kill switch functionality
    tests[:kill_switch] = test_kill_switch

    # Test traffic encryption
    tests[:traffic_encryption] = test_traffic_encryption

    passed = tests.values.all?

    {
      passed: passed,
      details: tests,
      message: passed ? "✅ Security tests passed" : "❌ Security tests failed"
    }
  end

  # Helper methods
  sig { params(url: String, expected_status: Integer).returns(T::Boolean) }
  def self.test_http_endpoint(url, expected_status: 200)
    uri = URI(url)
    response = Net::HTTP.get_response(uri)
    response.code.to_i == expected_status
  rescue => e
    puts "❌ HTTP test failed for #{url}: #{e.message}"
    false
  end

  sig { params(url: String, required_fields: T::Array[String]).returns(T::Boolean) }
  def self.test_json_endpoint(url, required_fields:)
    uri = URI(url)
    response = Net::HTTP.get_response(uri)
    return false unless response.code.to_i == 200

    data = JSON.parse(response.body)
    required_fields.all? { |field| data.key?(field) }
  rescue => e
    puts "❌ JSON test failed for #{url}: #{e.message}"
    false
  end

  sig { params(mode: String).returns(T::Boolean) }
  def self.test_mode_switch(mode)
    uri = URI("#{MOBILE_ROUTER_API}/api/mode")
    http = Net::HTTP.new(uri.host, uri.port)
    request = Net::HTTP::Post.new(uri)
    request.set_form_data("mode" => mode)

    response = http.request(request)
    response.code.to_i == 200
  rescue => e
    puts "❌ Mode switch test failed: #{e.message}"
    false
  end

  sig { params(vpn_type: String).returns(T::Boolean) }
  def self.test_vpn_connectivity(vpn_type)
    # Test if VPN tunnel is established by checking routing
    case vpn_type
    when "wireguard"
      system("docker exec lokiguard-mobile-router-test ip route show | grep wg-fast")
    when "v2ray"
      system("docker exec lokiguard-mobile-router-test pgrep v2ray")
    else
      false
    end
  end

  sig { params(results: T::Hash[Symbol, T::Hash[Symbol, T.untyped]]).void }
  def self.generate_report(results)
    report = {
      timestamp: Time.now.iso8601,
      summary: {
        total_tests: results.size,
        passed: results.count { |_, result| result[:passed] },
        failed: results.count { |_, result| !result[:passed] }
      },
      results: results
    }

    File.write("/results/integration-test-report.json", JSON.pretty_generate(report))

    puts "\n📊 Test Results Summary:"
    puts "Total Tests: #{report[:summary][:total_tests]}"
    puts "Passed: #{report[:summary][:passed]}"
    puts "Failed: #{report[:summary][:failed]}"

    results.each do |test_name, result|
      status = result[:passed] ? "✅" : "❌"
      puts "#{status} #{test_name}: #{result[:message]}"
    end
  end
end

# Run tests if this script is executed directly
IntegrationTestRunner.run_all_tests if __FILE__ == $0
```

### Test Runner Script
```bash
#!/bin/bash
# test-runner/run-tests.sh

set -e

echo "🚀 Starting LokiGuard Integration Tests"

# Wait for services to be ready
echo "⏳ Waiting for services to start..."
sleep 30

# Run Ruby integration tests
echo "🔍 Running integration tests..."
cd /app
ruby run_integration_tests.rb

# Run additional shell-based tests
echo "🔍 Running network tests..."
./test-network-connectivity.sh

# Run security tests
echo "🔍 Running security tests..."
./test-security.sh

echo "✅ All tests completed"
```

### CI/CD Integration
```yaml
# .github/workflows/integration-tests.yml
name: Integration Tests

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

jobs:
  integration-test:
    runs-on: ubuntu-latest

    steps:
    - uses: actions/checkout@v3

    - name: Set up Docker Buildx
      uses: docker/setup-buildx-action@v2

    - name: Build test images
      run: |
        docker-compose -f docker-compose.test.yml build

    - name: Run integration tests
      run: |
        docker-compose -f docker-compose.test.yml up --abort-on-container-exit

    - name: Collect test results
      if: always()
      run: |
        docker cp lokiguard-test-runner:/results ./test-results

    - name: Upload test results
      if: always()
      uses: actions/upload-artifact@v3
      with:
        name: integration-test-results
        path: test-results/

    - name: Clean up
      if: always()
      run: |
        docker-compose -f docker-compose.test.yml down -v
```

### Test Data Setup
```bash
#!/bin/bash
# setup-test-data.sh

# Create test directories
mkdir -p test-data/exit-node/keys
mkdir -p test-data/mobile-router/config
mkdir -p test-results

# Generate test keys for WireGuard
wg genkey | tee test-data/exit-node/keys/server.key | wg pubkey > test-data/exit-node/keys/server.pub
wg genkey | tee test-data/mobile-router/config/client.key | wg pubkey > test-data/mobile-router/config/client.pub

# Create test configuration files
cat > test-data/exit-node/.env <<EOF
NODE_NAME=test-exit-node
NODE_LOCATION=TEST
WIREGUARD_SERVER_KEY=$(cat test-data/exit-node/keys/server.key)
WIREGUARD_CLIENT_KEY=$(cat test-data/mobile-router/config/client.pub)
V2RAY_UUID=$(uuidgen)
EOF

cat > test-data/mobile-router/.env <<EOF
EXIT_NODES=http://172.20.0.10:8080
WIFI_SSID=LokiGuard-Test
DASHBOARD_PASSWORD=testpass123
WIREGUARD_CLIENT_KEY=$(cat test-data/mobile-router/config/client.key)
WIREGUARD_SERVER_KEY=$(cat test-data/exit-node/keys/server.pub)
TEST_MODE=true
EOF

echo "✅ Test data setup completed"
```

### Make Target for Easy Execution
```makefile
# Makefile
.PHONY: test-integration test-setup test-clean

test-setup:
	@echo "Setting up integration test environment..."
	./setup-test-data.sh

test-integration: test-setup
	@echo "Running integration tests..."
	docker-compose -f docker-compose.test.yml up --build --abort-on-container-exit
	@echo "Integration tests completed"

test-clean:
	@echo "Cleaning up test environment..."
	docker-compose -f docker-compose.test.yml down -v
	docker system prune -f
	rm -rf test-data test-results

test: test-integration test-clean
```

## Files to Create
- `tests/docker-compose.test.yml`
- `tests/test-runner/Dockerfile`
- `tests/test-runner/run_integration_tests.rb`
- `tests/test-runner/run-tests.sh`
- `tests/test-runner/test-network-connectivity.sh`
- `tests/test-runner/test-security.sh`
- `tests/setup-test-data.sh`
- `tests/Makefile`
- `.github/workflows/integration-tests.yml`
- `tests/README.md`

## Usage

### Local Development
```bash
# Run complete integration test suite
make test

# Run tests without cleanup (for debugging)
make test-integration

# Clean up test environment
make test-clean
```

### CI/CD
Tests automatically run on:
- Push to main/develop branches
- Pull requests
- Manual workflow dispatch

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #004 (Exit Node API Endpoints)
- Issue #006 (WireGuard Client/Server Configuration)
- Issue #007 (V2Ray/VMess Stealth VPN Setup)

## Priority
High - Essential for ensuring system reliability

## Labels
`testing`, `integration`, `docker`, `ci-cd`, `automation`, `phase-2`
