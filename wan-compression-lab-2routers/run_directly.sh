#!/bin/bash

# Portable runner for WAN Compression Lab 2 Routers.
# Place this file inside the wan-compression-lab-2routers folder,
# make it executable, and run it from there.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [ ! -f run_experiment_2routers.sh ]; then
  echo "ERROR: run_experiment_2routers.sh not found in $SCRIPT_DIR"
  echo "Please move this file into the wan-compression-lab-2routers folder."
  exit 1
fi

echo "=== WAN Compression Lab Portable Runner ==="

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker is required. Install Docker first."
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 is required. Install Python 3 first."
  exit 1
fi

if [ "$(id -u)" -ne 0 ] && ! command -v sudo >/dev/null 2>&1; then
  echo "ERROR: root privileges are required to create network veth pairs."
  echo "Run this script as root or install sudo."
  exit 1
fi

chmod +x run_experiment_2routers.sh scripts/*.sh scripts/*.py 2>/dev/null || true

./run_experiment_2routers.sh
