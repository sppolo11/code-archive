#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="reb-validate-timescale:0.1"
docker build -t "${IMAGE_NAME}" .
