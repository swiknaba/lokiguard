# Component memory

- Fast (WireGuard) changes need no staged migration, legacy-peer support, or address preservation. All peers can be reconfigured together, and packages on the exit node and routers can be updated. The user decided this on 2026-12-06 and overruled an inferred staged-rollout requirement.
- REALITY `mldsa65Seed` breaks Ghost connections on targets with a certificate chain of 3,500 bytes or less, also for clients without `mldsa65Verify`. Measure each target with `xray tls ping` first. A local test on 2026-12-06 with Xray 26.11.9 found only `slack.com` usable. `teams.live.com` (P-384 key exchange) failed even without ML-DSA-65.
- Keep `fp=chrome` in Ghost share links. A local test on 2026-12-06 showed that Xray 26.10.21 and 26.11.9 REALITY servers reject clients with the `ios`, `android`, or `edge` fingerprints. The `chrome`, `firefox`, and `safari` fingerprints connect.
