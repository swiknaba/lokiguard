---
title: CI/CD - Build Docker images on GitHub Actions
priority: low
status: backlog
---

# CI/CD Pipeline for Docker Images

## Objective
Automate Docker image builds using GitHub Actions when pushing to `main` branch.

## Requirements

1. **Build on Push to Main**
   - Trigger on push to `main` branch
   - Cross-compile for `linux/arm64` (Raspberry Pi)
   - Push to GitHub Container Registry (`ghcr.io`)

2. **Authentication**
   - Use `GITHUB_TOKEN` for pushing to ghcr.io
   - Set up PAT or deploy token for Pi to pull private images

3. **Workflow Steps**
   ```yaml
   - Checkout code
   - Set up Docker Buildx
   - Login to ghcr.io
   - Build and push multi-arch image
   - Tag with git SHA and 'latest'
   ```

4. **Pi Deployment**
   - Document how to `docker login ghcr.io` on Pi
   - Consider: auto-deploy webhook or SSH action

## Implementation Notes
- Image: `ghcr.io/swiknaba/lokiguard-mobile-router`
- Keep images private (inherit from repo visibility)
- Consider caching for faster builds

## Acceptance Criteria
- [ ] GitHub Actions workflow file created
- [ ] Image builds and pushes on merge to main
- [ ] Pi can pull and run the image
- [ ] README updated with deployment instructions
