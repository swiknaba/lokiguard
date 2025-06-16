# Project Structure Setup

## Description
Set up the basic project structure for LokiGuard with proper directories and initial files.

## Acceptance Criteria
- [ ] Create main project structure with `exit-node/` and `mobile-router/` directories
- [ ] Add `.gitignore` file with appropriate entries for Ruby, Docker, and system files
- [ ] Create initial `README.md` with project overview and setup instructions
- [ ] Add `docs/` directory with placeholder files
- [ ] Create `.env.example` files for both exit-node and mobile-router

## File Structure to Create
```
lokiguard/
├── .gitignore
├── README.md
├── exit-node/
│   ├── .env.example
│   ├── wireguard/
│   ├── v2ray/
│   └── api-controller/
├── mobile-router/
│   ├── .env.example
│   ├── config/
│   └── web-dashboard/
└── docs/
    ├── setup-guide.md
    └── troubleshooting.md
```

## Technical Details
- Use standard Ruby `.gitignore` patterns
- Include Docker-specific ignores (containers, volumes, etc.)
- Add Alpine Linux and Raspberry Pi specific ignores

## Priority
High - Required before any other development can begin

## Labels
`enhancement`, `setup`, `phase-1`
