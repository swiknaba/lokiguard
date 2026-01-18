# LokiGuard Project Overview

## Project Description
LokiGuard is a portable Raspberry Pi-based VPN router that creates secure tunnels through self-hosted exit nodes using WireGuard (fast) and V2Ray/VMess (stealth) protocols. It provides a secure WiFi network for hotel/public WiFi scenarios with automatic failover and user-friendly web management.

## Development Phases

### Phase 1: Core Infrastructure (Issues #001-#005)
**Goal**: Establish basic project structure and core services

**Issues**:
- #001: Project Structure Setup
- #002: Exit Node Docker Compose Setup
- #003: Mobile Router Docker Compose Setup
- #004: Exit Node API Endpoints
- #005: Mobile Router Web Dashboard

**Deliverables**:
- Basic project structure
- Docker containers for exit nodes and mobile router
- Ruby API endpoints with health checks
- Web dashboard for configuration

### Phase 2: VPN Integration (Issues #006-#008, #016, #017, #019)
**Goal**: Implement VPN protocols, routing, and supporting infrastructure

**Issues**:
- #006: WireGuard Client/Server Configuration
- #007: V2Ray/VMess Stealth VPN Setup
- #008: Traffic Routing System
- #016: Automated Integration Testing System
- #017: SSH Bastion Jump Host Setup
- #019: Dynamic DNS (DDNS) Support

**Deliverables**:
- Working WireGuard tunnels
- V2Ray stealth protocol implementation
- Intelligent traffic routing between modes
- Multiple exit node support
- Automated testing pipeline
- Secure SSH access to exit nodes
- DDNS for dynamic IP home nodes

### Phase 3: User Experience (Issues #009-#012)
**Goal**: Enhance user experience and reliability

**Issues**:
- #009: Captive Portal Proxy Implementation
- #010: Auto-Failover and Health Check System
- #011: Enhanced Status Dashboard with Real-Time Updates
- #012: Security Hardening and Kill Switch Implementation

**Deliverables**:
- Captive portal handling for hotel WiFi
- Automatic failover between nodes/modes
- Real-time web dashboard with WebSocket updates
- Security hardening and kill switch protection

### Phase 4: Polish & Reliability (Issues #013-#015, #018)
**Goal**: Production-ready features and optimizations

**Issues**:
- #013: Logging and Monitoring System
- #014: Automatic Update System
- #015: Performance Optimization and Hardware Support
- #018: Emergency Panic Endpoint (Optional)

**Deliverables**:
- Comprehensive logging and metrics
- Automatic container updates with rollback
- Performance optimizations and LED/OLED support
- Emergency shutdown capability for high-risk situations

## Issue Dependencies

### Critical Path
```
#001 (Project Structure)
├── #002 (Exit Node Docker)
│   ├── #004 (Exit Node APIs)
│   ├── #006 (WireGuard Setup)
│   ├── #007 (V2Ray Setup)
│   ├── #017 (SSH Bastion) ← NEW
│   └── #019 (DDNS Support) ← NEW
├── #003 (Mobile Router Docker)
│   ├── #005 (Web Dashboard)
│   ├── #008 (Traffic Routing) ← depends on #006, #007
│   ├── #009 (Captive Portal) ← depends on #005
│   ├── #010 (Health Checks) ← depends on #006, #007, #008
│   ├── #011 (Enhanced Dashboard) ← depends on #005, #010
│   ├── #012 (Security) ← depends on #008
│   ├── #013 (Logging) ← depends on #003, #005
│   ├── #014 (Updates) ← depends on #003, #005, #013
│   ├── #015 (Performance) ← depends on #003, #005, #013
│   └── #018 (Panic Endpoint) ← depends on #005, #012 (Optional)
└── #016 (Integration Testing) ← depends on #002, #003, #006, #007
```

### Parallel Development Opportunities
- **Exit Node work** (#002, #004, #006, #007, #017, #019) can be developed in parallel
- **Mobile Router work** (#003, #005) can start after #001
- **Phase 3 issues** (#009-#012) can be developed in parallel after Phase 2
- **Phase 4 issues** (#013-#015, #018) can be developed in parallel after Phase 3
- **Integration Testing** (#016) should be set up early to validate other work

## Technical Architecture

### Technology Stack
- **OS**: Alpine Linux (all components)
- **Orchestration**: Docker Compose
- **Mobile Router Backend**: Ruby with Kirei Framework
- **Mobile Router Frontend**: Plain HTML/JavaScript with TailwindCSS
- **VPN Protocols**: WireGuard, V2Ray/VMess
- **Monitoring**: Custom Ruby services with JSON logging

### Network Architecture
```
[Hotel WiFi] → [wlan0] → [Raspberry Pi] → [VPN Tunnel] → [Exit Node] → [Internet]
                             ↓
[Client Devices] → [wlan1/LokiGuard-WiFi] → [Same Tunnel]
```

### Exit Nodes
- **Home Node**: Raspberry Pi or server at home
- **Cloud Nodes**: VPS instances (AWS, DigitalOcean, etc.)
- **Services**: WireGuard server, V2Ray server, Ruby API, nginx

### Mobile Router
- **Hardware**: Raspberry Pi with dual WiFi
- **Services**: All-in-one container with networking, VPN clients, web dashboard
- **Features**: Mode switching, health monitoring, captive portal handling

## Development Workflow

### Getting Started
1. **Start with Issue #001**: Set up project structure
2. **Parallel Development**: Work on #002 and #003 simultaneously
3. **Build APIs**: Implement #004 for exit node communication
4. **Add VPN Protocols**: Implement #006 and #007
5. **Complete Core**: Finish #005 and #008 for basic functionality
6. **Enhance UX**: Add Phase 3 features (#009-#012)
7. **Polish**: Add Phase 4 features (#013-#015)

### Milestone Targets
- **Alpha Release**: Phase 1 complete (basic functionality)
- **Beta Release**: Phase 2 complete (full VPN functionality)
- **RC Release**: Phase 3 complete (production UX)
- **v1.0 Release**: Phase 4 complete (fully polished)

## Testing Strategy

### Unit Testing
- Ruby services with RSpec
- API endpoint testing
- VPN configuration validation

### Integration Testing
- Docker container integration
- VPN tunnel establishment
- Failover scenarios
- Captive portal handling

### System Testing
- Full deployment on Raspberry Pi
- Real-world hotel WiFi testing
- Performance benchmarking
- Security validation

## Documentation Requirements

### User Documentation
- Installation guides for exit nodes and mobile router
- User manual for web dashboard
- Troubleshooting guide
- Security best practices

### Developer Documentation
- API documentation
- Architecture overview
- Contributing guidelines
- Development setup instructions

## Success Criteria

### Functional Requirements
- ✅ Connects to hotel WiFi (including captive portals)
- ✅ Provides secure WiFi network for client devices
- ✅ Routes traffic through self-hosted exit nodes
- ✅ Supports both fast (WireGuard) and stealth (V2Ray) modes
- ✅ Automatic failover between exit nodes
- ✅ Web-based configuration and monitoring
- ✅ Kill switch protection against traffic leaks

### Performance Requirements
- Minimum 10 Mbps throughput on WireGuard
- Maximum 500ms latency through VPN tunnels
- Failover time under 30 seconds
- Dashboard response time under 2 seconds
- 99% uptime for exit nodes

### Security Requirements
- No DNS leaks detected
- All traffic encrypted end-to-end
- Secure API endpoints with authentication
- Regular security updates
- Hardened system configuration

## Project Timeline

### Phase 1 (Weeks 1-3)
- Project setup and Docker infrastructure
- Basic API and web dashboard

### Phase 2 (Weeks 4-6)
- VPN protocol implementation
- Traffic routing system

### Phase 3 (Weeks 7-9)
- User experience enhancements
- Security hardening

### Phase 4 (Weeks 10-12)
- Performance optimization
- Production readiness features

**Total Estimated Time**: 12 weeks for v1.0 release

## Labels Used

- `setup`: Project infrastructure and setup
- `enhancement`: New features and improvements
- `docker`: Docker-related work
- `infrastructure`: Core system components
- `ruby`: Ruby backend development
- `api`: API endpoint development
- `web`: Web dashboard and frontend
- `ui`: User interface improvements
- `vpn`: VPN protocol implementation
- `wireguard`: WireGuard-specific work
- `v2ray`: V2Ray-specific work
- `stealth`: Stealth/obfuscation features
- `networking`: Network configuration and routing
- `iptables`: Firewall and routing rules
- `security`: Security features and hardening
- `hardening`: System security improvements
- `kill-switch`: Kill switch functionality
- `dns`: DNS configuration and leak prevention
- `ddns`: Dynamic DNS support
- `ssh`: SSH access and management
- `user-experience`: UX improvements
- `real-time`: Real-time features
- `dashboard`: Web dashboard features
- `reliability`: Reliability and stability features
- `monitoring`: Monitoring and health checks
- `failover`: Failover functionality
- `logging`: Logging and audit trails
- `metrics`: Performance metrics
- `updates`: Update system
- `maintenance`: Maintenance features
- `performance`: Performance optimization
- `hardware`: Hardware-specific features
- `raspberry-pi`: Raspberry Pi specific work
- `led`: LED indicator features
- `oled`: OLED display features
- `testing`: Automated testing and CI/CD
- `integration`: Integration testing
- `ci-cd`: Continuous integration/deployment
- `emergency`: Emergency features (panic button, etc.)
- `optional`: Nice-to-have features, not required for v1.0
- `phase-1`, `phase-2`, `phase-3`, `phase-4`: Development phases

## Issue Summary

| Issue | Title | Phase | Priority |
|-------|-------|-------|----------|
| #001 | Project Structure Setup | 1 | High |
| #002 | Exit Node Docker Compose Setup | 1 | High |
| #003 | Mobile Router Docker Compose Setup | 1 | High |
| #004 | Exit Node API Endpoints | 1 | High |
| #005 | Mobile Router Web Dashboard | 1 | High |
| #006 | WireGuard Client/Server Configuration | 2 | High |
| #007 | V2Ray/VMess Stealth VPN Setup | 2 | High |
| #008 | Traffic Routing System | 2 | High |
| #009 | Captive Portal Proxy Implementation | 3 | Medium |
| #010 | Auto-Failover and Health Check System | 3 | High |
| #011 | Enhanced Status Dashboard with Real-Time Updates | 3 | Medium |
| #012 | Security Hardening and Kill Switch Implementation | 3 | High |
| #013 | Logging and Monitoring System | 4 | Medium |
| #014 | Automatic Update System | 4 | Medium |
| #015 | Performance Optimization and Hardware Support | 4 | Low |
| #016 | Automated Integration Testing System | 2 | High |
| #017 | SSH Bastion Jump Host Setup | 2 | Medium |
| #018 | Emergency Panic Endpoint Implementation | 4 | Low (Optional) |
| #019 | Dynamic DNS (DDNS) Support | 2 | Medium |

This comprehensive overview provides the roadmap for building LokiGuard from initial setup to production-ready release!
