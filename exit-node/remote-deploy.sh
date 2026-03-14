#!/bin/bash
set -e
export GIT_SHA=88f1a0d
cd /root/exit-node
docker-compose down || true
docker rm -f lokiguard-api lokiguard-wireguard lokiguard-bastion lokiguard-v2ray || true
docker-compose build --build-arg GIT_SHA=$GIT_SHA --no-cache
docker-compose up -d
