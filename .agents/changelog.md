# Agent changelog

- 2026-12-06: Required a per-peer WireGuard PSK on both Fast ends, with operator add and remove commands and a one-time cutover, for post-quantum resistance.
- 2026-12-06: Removed open WireGuard peer enrollment and the API Docker socket mount to stop unapproved peers and limit API privileges.
- 2026-12-06: Recorded measured Ghost ML-DSA-65 target compatibility, because only targets with long certificate chains work.
- 2026-12-06: Updated Xray to 26.11.9 on the exit node and the router to get matched REALITY features on both ends.
- 2026-12-06: Updated Ruby to 4.0.10 in both backends and the repository root to use the current patch release.
- 2026-12-06: Moved WireGuard peer management to an operator-only Compose service, so the public API cannot read PSKs or the server private key.
- 2026-12-06: Removed the Teams Ghost target, because Ghost does not connect through it.
- 2026-12-06: Made V2Ray, Traefik, and the subscription use one WebSocket path, because the subscription could fail or publish a stale path.
- 2026-12-06: Made the exit-node deploy back up the server state, pin the deployed images, wait for healthy services, and send traffic through every subscription link, so a broken deploy fails and can be rolled back.
- 2026-12-06: Made the WireGuard peer operator command boot the app like the API, so app code needs no standard-library requires.
