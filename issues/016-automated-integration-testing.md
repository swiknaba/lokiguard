# Automated Integration Testing

## Description
Create basic integration tests to verify LokiGuard components work together.

## Acceptance Criteria
- [ ] Docker Compose test environment
- [ ] Basic smoke tests for container startup
- [ ] API endpoint tests
- [ ] VPN tunnel connectivity test
- [ ] Simple CI integration

## Test Environment

### Docker Compose for Testing
```yaml
# docker-compose.test.yml
version: '3.8'

networks:
  lokiguard-test:
    driver: bridge

services:
  exit-node:
    build: ./exit-node
    container_name: lokiguard-exit-test
    networks:
      - lokiguard-test

  mobile-router:
    build: ./mobile-router
    container_name: lokiguard-router-test
    networks:
      - lokiguard-test
    environment:
      - EXIT_NODES=http://exit-node:8080
      - TEST_MODE=true
    depends_on:
      - exit-node
```

## Test Script

```bash
#!/bin/bash
# test.sh - Basic integration tests

set -e

echo "Starting test environment..."
docker compose -f docker-compose.test.yml up -d

echo "Waiting for services..."
sleep 30

echo "Test 1: Exit node health check"
curl -f http://localhost:8081/healthz && echo "PASS" || echo "FAIL"

echo "Test 2: Exit node public key"
curl -f http://localhost:8081/public-key && echo "PASS" || echo "FAIL"

echo "Test 3: Mobile router health check"
curl -f http://localhost:8082/healthz && echo "PASS" || echo "FAIL"

echo "Test 4: Mobile router status API"
curl -f http://localhost:8082/api/status && echo "PASS" || echo "FAIL"

echo "Cleaning up..."
docker compose -f docker-compose.test.yml down

echo "Tests completed"
```

## CI/CD Integration

### GitHub Actions (Simple)
```yaml
# .github/workflows/test.yml
name: Test

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Run tests
        run: ./test.sh
```

## Files to Create
- `docker-compose.test.yml`
- `test.sh`
- `.github/workflows/test.yml`

## Future Enhancements (Not v1)
- VPN tunnel throughput tests
- Failover scenario tests
- Security tests (DNS leak, kill switch)
- Comprehensive test suite

## Dependencies
- Issue #002 (Exit Node Docker Compose Setup)
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
Medium

## Labels
`testing`, `ci-cd`, `phase-2`
