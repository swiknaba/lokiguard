# Project Issues & TODOs

## Optimization
- [ ] **Switch to Raspberry Pi OS Lite**: The current deployment uses the Desktop version (Trixie) which includes ~1GB of unnecessary packages (Chromium, Firefox, VLC, CUPS) slowing down the initial provisioning significantly. 
    - Goal: Use Lite image for production router.
    - Implementation: Verify which Lite image works with Zero 2 W wifi firmware and update `setup_sd_card.sh` or instructions.

## Scripts
- [ ] **Refine setup_sd_card.sh**: The bash script for flashing is currently marked unreliable due to `rpi-imager` CLI complexity with Trixie. 
    - Goal: Fix the script to reliably pre-configure Trixie/Bookworm without needing the GUI.

## Feature Requests
- [ ] **WiFi AP Status**: (Done in current deploy) Add status/restart to dashboard.
- [ ] **Peer Persistence**: (Done in code, verify on next exit-node deploy) Ensure peers save to `/data` not `/wireguard`.
