# TLS Certificates

Place your Cloudflare Origin Certificate files here:

- `cert.pem` — The origin certificate
- `key.pem` — The private key

## How to get these from Cloudflare

1. Go to **Cloudflare Dashboard** → **SSL/TLS** → **Origin Server**
2. Click **Create Certificate**
3. Select **ECC** key type (preferred — faster handshakes, smaller keys, matches modern site fingerprints)
4. Add `*.reinmiedl.com` and `reinmiedl.com` as hostnames
5. Choose certificate validity (15 years recommended)
6. Click **Create**
7. Save the certificate as `cert.pem` and the private key as `key.pem` in this directory

> ⚠️ These files are gitignored. Never commit TLS private keys to version control.

Find the certificates here: https://start.1password.com/open/i?a=PBBFARS6Q5EOXC5WXOS6TQFRMQ&v=oa7fc4gu5ka2mjpzceexnx3yoq&i=kuuz2ihw4ihjann3eygh5dwwkm&h=my.1password.com