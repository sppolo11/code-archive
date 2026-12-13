import tempfile
from pathlib import Path

from utils.partition import normalized_key


def upload_normalized_partitions(client, bucket, df, source):
    with tempfile.TemporaryDirectory() as tmpdir:
        for (year, month), part_df in df.groupby(["year", "month"]):
            filename = f"building_energy_{year}{month}.csv"
            output_path = Path(tmpdir) / filename

            part_df.to_csv(output_path, index=False, encoding="utf-8-sig")

            key = normalized_key(
                source=source,
                year=year,
                month=month,
                filename=filename,
            )

            client.fput_object(bucket, key, str(output_path))
            print(f"uploaded normalized: s3://{bucket}/{key}")
