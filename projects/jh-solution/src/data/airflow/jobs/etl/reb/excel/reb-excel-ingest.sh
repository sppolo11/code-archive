#!/bin/bash

docker run --rm \
  --network mlops-network \
  -v ~/data/incoming/reb/excel:/data \
  -e MINIO_ENDPOINT=minio:9000 \
  -e MINIO_ACCESS_KEY=admin \
  -e MINIO_SECRET_KEY=jhsolution \
  -e RAW_BUCKET=raw-data \
  -e NORMALIZED_BUCKET=normalized-data \
  -e SOURCE_NAME=reb \
  -e FILE_TYPE=xlsx \
  -e INPUT_FILE=/data/2025.xlsx \
  reb-excel-ingest:0.1
