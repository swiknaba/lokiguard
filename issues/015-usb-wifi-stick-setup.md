# Issue 015: USB WiFi Stick Setup

## Priority: HIGH

## Description
Configure the Anadol USB WiFi stick on the Raspberry Pi to enable the mobile router to broadcast its own secure WiFi network (`wlan1`) while consuming upstream WiFi (`wlan0`) from the Pi's built-in adapter.

## Tasks
- [ ] Identify the USB WiFi stick chipset (likely RTL8188EU or similar)
- [ ] Install necessary drivers on Raspberry Pi OS
- [ ] Configure `hostapd` to use the USB WiFi adapter for AP mode
- [ ] Test WiFi hotspot creation with phone as client
- [ ] Verify traffic routing from `wlan1` → VPN → upstream

## Hardware
- **Adapter**: Anadol 150Mbit USB WiFi Stick
- **Pi**: Raspberry Pi Zero 2 W

## Expected Outcome
Phone can connect to `LokiGuard` WiFi SSID and all traffic is tunneled through VPN.

## Dependencies
- Working VPN connection (completed ✅)
