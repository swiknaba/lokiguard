# VPN key hardening

This change is a precaution. It does not respond to an incident or to a known break of the elliptic-curve cryptography in WireGuard.

Fast mode (WireGuard) mixes a preshared key (PSK) into each handshake. WireGuard specifies the PSK as an optional layer "for post-quantum resistance" ([wg(8)](https://git.zx2c4.com/wireguard-tools/about/src/man/wg.8), [protocol](https://www.wireguard.com/protocol/)). The PSK protects recorded traffic against a future quantum attacker only while the PSK stays secret. For this reason, never send a PSK over a channel that uses only classical key exchange.

## How Fast peers work

- Each router has one WireGuard key pair in `/data/wireguard` on its `lokiguard-data` volume. The first Fast attempt creates the key pair.
- An operator registers the router's public key on the exit node. Registration assigns an address and creates one random 32-byte PSK.
- Only the operator transfers the PSK to the router. `/api/register-peer` returns only the assigned address.
- The exit node does not start if the PSK file of a registered peer is missing or invalid.
- The router does not start Fast without the PSK file for the selected exit node. The router keeps one PSK file for each exit node.

The exit node's `wireguard-psks` and `wireguard-data` volumes contain PSKs and the server private key. The public API mounts neither. The router's `lokiguard-data` volume and all backups also contain keys. Protect them.

## Add a Fast peer

Run the exit-node commands in the exit-node Compose directory. Run the router commands in the router Compose directory.

1. On the router, read the public key. If the file does not exist, start Fast once. That attempt creates the key and then fails.

   ```sh
   docker compose exec -T lokiguard-router cat /data/wireguard/publickey
   ```

2. On the exit node, register the key. The command prints the exit node PSK file and the router PSK file. A repeated command keeps the same PSK and address.

   ```sh
   docker compose run --rm --build wireguard-peer add "$client_public_key"
   ```

3. On the exit node, copy the PSK file to a private transfer directory.

   ```sh
   install -d -m 700 psk-transfer
   docker compose cp "wireguard:$exit_node_psk_file" psk-transfer/presharedkey
   ```

4. Move `psk-transfer/presharedkey` to the router host. Use an in-person transfer or an authenticated administrative channel with hybrid post-quantum key exchange. For SSH, `ssh -v` must show `mlkem768x25519-sha256` or `sntrup761x25519-sha512`. Through the same channel, compare both public keys with this command on the exit node:

   ```sh
   docker compose exec -T wireguard cat /peers/publickey
   ```

5. On the router, install the file. The `stat` output must be `root 600 45`.

   ```sh
   docker compose exec -T lokiguard-router install -d -m 700 /data/wireguard/preshared-keys
   docker compose cp psk-transfer/presharedkey "lokiguard-router:$router_psk_file"
   docker compose exec -T lokiguard-router stat -c '%U %a %s' "$router_psk_file"
   ```

6. Remove `psk-transfer` on both hosts.
7. On the exit node, check the registry, then restart WireGuard. The restart briefly interrupts all Fast peers on this exit node.

   ```sh
   docker compose exec -T wireguard bash /render-peers.sh --check /peers /psks
   docker compose restart wireguard
   ```

8. Start Fast on the router. On the exit node, confirm a recent handshake for the router's public key.

   ```sh
   docker compose exec -T wireguard wg show wg0 latest-handshakes
   ```

## Remove a Fast peer

Removal deletes the registry record and the exit node PSK file. If you add the same key again, it gets a new PSK.

```sh
docker compose run --rm --build wireguard-peer remove "$client_public_key"
docker compose restart wireguard
```

Delete the PSK file from the router too.

## If WireGuard does not start

The exit node log identifies the invalid registry line or PSK file. The log never contains PSKs.

```sh
docker compose logs --tail 20 wireguard
```

## One-time cutover

All routers change to PSKs together. Fast is unavailable on each router from the exit node update until that router has its PSK.

1. Record the public key of each router (step 1 above).
2. Run `scripts/deploy-exit-node.sh`. The new registry starts empty.
3. For each router, do steps 2 to 6 of "Add a Fast peer".
4. Do step 7 once.
5. Build and deploy each router with `scripts/build-mobile-router.sh` and `scripts/deploy-mobile-router.sh`. Then do step 8 on each router. If Fast is still selected after a failed attempt, use **Reconnect**.
6. Delete the `api-data` volume of the former open registration. Find its name with `docker volume ls`.

## Ghost mode compatibility

The exit node and the router pin Xray `26.11.9`. Ghost does not use ML-DSA-65 yet.

REALITY adds the ML-DSA-65 signature to the certificate. Xray requires a target certificate chain longer than 3,500 bytes ([REALITY documentation](https://xtls.github.io/en/config/transports/reality.html)). Measure a target with `xray tls ping <domain>`.

A local test with Xray `26.11.9` on both ends gave these results on 2026-12-06:

| Target | Chain length | Hybrid key exchange | Ghost without ML-DSA-65 | Ghost with ML-DSA-65 |
|---|---|---|---|---|
| `web.whatsapp.com` | 2,866 bytes | yes | works | fails |
| `slack.com` | 4,050 bytes | no, X25519 | works | works |
| `discord.com` | 2,471 bytes | yes | works | fails |

Ghost also failed with `teams.live.com` (P-384 key exchange), so the exit node no longer offers it.

With ML-DSA-65 on a target that is too short, connections fail also for clients without `mldsa65Verify`. Enable it only on an inbound whose target passes the length check.

To enable ML-DSA-65 on a qualifying inbound:

1. Configure `mldsa65Seed` on that server inbound only.
2. Deliver the matching `mldsa65Verify` value to clients through an authenticated channel. In share links, the `pqv` parameter carries it.
3. Verify locally that the correct key connects and a wrong key fails.

ML-DSA-65 adds a post-quantum signature. It does not change the key exchange. The REALITY client uses `X25519MLKEM768` automatically when the target supports it. Treat optional VLESS encryption as a separate change ([VLESS documentation](https://xtls.github.io/en/config/inbounds/vless.html)).

## Deployment check

`scripts/deploy-exit-node.sh` runs `scripts/verify-exit-node.sh` after the deploy. It sends one request through each subscription link with the pinned Xray client. It cannot test a specific client app.

## Local regression checks

- Run `STATSD_ENV=development ruby spec/wireguard_peers_test.rb` from `exit-node/backend` with its bundled gems available.
- Run `bash tests/wireguard-config.sh router` from the repository root with Bash 4 or later, Ruby, OpenSSL, and `envsubst`.
- Run `bash tests/wireguard-config.sh server` on Linux with Bash 4 or later, `sha256sum`, and `stat`.
