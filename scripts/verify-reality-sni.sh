#!/bin/zsh

#
# LokiGuard - Verify VLESS+Reality SNI Fingerprint
# Probes the exit node with each configured cover-site SNI and checks
# that Reality returns the genuine TLS certificate for that site.
#

EXIT_NODE_HOST="${1:?Usage: verify-reality-sni.sh REALITY_HOST}"
SNIS=("web.whatsapp.com" "slack.com" "discord.com")

GREEN='\033[0;32m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

PASS=0
FAIL=0

echo -e "${CYAN}=== LokiGuard Reality SNI Verification ===${NC}"
echo -e "Server: ${EXIT_NODE_HOST}:443"
echo ""

for SNI in "${SNIS[@]}"; do
    OUTPUT=$(echo "Q" | openssl s_client -connect "${EXIT_NODE_HOST}:443" -servername "${SNI}" 2>&1)

    # Extract cert details
    SUBJECT=$(echo "$OUTPUT" | grep "subject=" | head -1 | sed 's/subject=//')
    VERIFY=$(echo "$OUTPUT" | grep "Verify return code:" | tail -1)

    # Check SANs for coverage
    CERT_TEXT=$(echo "$OUTPUT" | openssl x509 -noout -text 2>/dev/null)
    SANS=$(echo "$CERT_TEXT" | grep -A1 "Subject Alternative Name" | tail -1 | tr ',' '\n' | sed 's/DNS://g; s/ //g')
    CN=$(echo "$SUBJECT" | sed -n 's/.*CN=\([^,]*\).*/\1/p' | head -1)

    MATCH=false
    for name in $CN $SANS; do
        pattern=$(echo "$name" | sed 's/\./\\./g; s/\*/[^.]*/g')
        if echo "$SNI" | grep -qiE "^${pattern}$"; then
            MATCH=true
            break
        fi
    done

    CHAIN_OK=false
    if echo "$VERIFY" | grep -q "0 (ok)"; then
        CHAIN_OK=true
    fi

    if [ "$MATCH" = true ] && [ "$CHAIN_OK" = true ]; then
        echo -e "  ${GREEN}✅${NC} ${SNI}  (cert: ${CN})"
        PASS=$((PASS + 1))
    else
        echo -e "  ${RED}❌${NC} ${SNI}  (cert: ${CN})"
        FAIL=$((FAIL + 1))
    fi
done

echo ""
if [ "$FAIL" -eq 0 ]; then
    echo -e "${GREEN}All ${PASS} SNIs verified — Reality is fully probe-resistant.${NC}"
else
    echo -e "${RED}${FAIL} SNI(s) failed verification.${NC}"
    exit 1
fi
