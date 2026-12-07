#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="reb-load-timescale:0.1"
docker build -t "${IMAGE_NAME}" .
