from datetime import datetime
from pathlib import Path

from utils.partition import raw_key


def upload_raw_file(client, bucket, input_file, source, file_type):
    input_path = Path(input_file)

    now = datetime.now()
    ingest_year = f"{now.year:04d}"
    ingest_month = f"{now.month:02d}"
    ingest_day = f"{now.day:02d}"

    key = raw_key(
        source=source,
        file_type=file_type,
        ingest_year=ingest_year,
        ingest_month=ingest_month,
        ingest_day=ingest_day,
        filename=input_path.name,
    )

    client.fput_object(bucket, key, str(input_path))
    print(f"uploaded raw: s3://{bucket}/{key}")

    return key
