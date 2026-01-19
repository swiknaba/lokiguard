#!/bin/bash

# Apple's captive portal detection endpoint
# Use curl with a short timeout
RESPONSE=$(curl -s -m 5 http://captive.apple.com/hotspot-detect.html 2>/dev/null)

if echo "$RESPONSE" | grep -q "Success"; then
  echo "CONNECTED"
else
  # Check if we got a redirect or different content
  # We check HTTP code. 302/307 usually means portal.
  # Sometimes 200 OK but with different content (not "Success") also means portal.
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -m 5 http://captive.apple.com/hotspot-detect.html 2>/dev/null)
  
  if [ "$HTTP_CODE" = "302" ] || [ "$HTTP_CODE" = "307" ]; then
    echo "CAPTIVE_PORTAL"
  elif [ "$HTTP_CODE" = "200" ]; then
    # It returned 200 but didn't contain "Success". It's likely a portal page serving 200 OK.
    echo "CAPTIVE_PORTAL"
  else
    echo "NO_INTERNET"
  fi
fi
