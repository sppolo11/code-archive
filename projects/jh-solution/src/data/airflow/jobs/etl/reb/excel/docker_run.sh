docker run --rm \
  --network mlops-network \
  -v ~/data/incoming/reb/excel:/data \
  -e MINIO_ENDPOINT=minio:9000 \
  -e MINIO_ACCESS_KEY=admin \
  -e MINIO_SECRET_KEY=jhsolution \
  -e RAW_BUCKET=raw-data \
  -e NORMALIZED_BUCKET=normalized-data \
  -e SOURCE_NAME=reb \
  -e INPUT_FILE=/data/2025.xlsx \
  energy-ingest:0.1
