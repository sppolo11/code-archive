#!/usr/bin/env bash
set -euo pipefail

docker run --rm --network suwon-net --env-file .env weather-kma-ultra-srt-ncst-validate-timescale:0.1
