#!/bin/bash
set -e

apt-get update
apt-get install -y python3 iproute2 iputils-ping netcat-openbsd lz4 zstd gzip bc iptables tcpdump docker.io >/dev/null
mkdir -p /scripts /data /results
