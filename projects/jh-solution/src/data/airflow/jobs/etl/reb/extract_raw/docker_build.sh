#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="reb-extract-raw:0.1"
docker build -t "${IMAGE_NAME}" .
