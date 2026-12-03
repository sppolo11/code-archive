#!/bin/bash

set -e

cd "$(dirname "$0")/.."

set -a
source .env
set +a

/usr/bin/python3 scripts/weekly_report.py

