#!/bin/bash
set -e

CONFIG_DIR="/data"
mkdir -p "${CONFIG_DIR}"

if [ ! -f "${CONFIG_DIR}/uuid" ]; then
    echo "Warning: uuid not found in ${CONFIG_DIR}. It will be generated on container start."
else
    echo "Existing UUID found: $(cat ${CONFIG_DIR}/uuid)"
fi

echo "V2Ray setup script complete."
