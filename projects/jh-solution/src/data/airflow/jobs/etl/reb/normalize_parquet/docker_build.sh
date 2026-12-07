#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="reb-normalize-parquet:0.1"
docker build -t "${IMAGE_NAME}" .
