import traceback
import os
import sys
import shutil
from pathlib import Path

import pandas as pd

from utils.minio_client import get_minio_client, ensure_bucket

from services.landing import upload_raw_file
from services.parser import read_excel_sheets
from services.normalize import normalize_energy_sheet
from services.uploader import upload_normalized_partitions
from services.manifest import (
    load_manifest,
    save_manifest,
    calculate_checksum,
    is_already_processed,
    mark_processed,
    mark_processing,
    mark_failed,
    manifest_lock,
)


RAW_BUCKET = os.getenv("RAW_BUCKET", "raw-data")
NORMALIZED_BUCKET = os.getenv("NORMALIZED_BUCKET", "normalized-data")

SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
FILE_TYPE = os.getenv("FILE_TYPE", "xlsx")

INPUT_DIR = os.getenv("INPUT_DIR", "/data/incoming")
PROCESSED_DIR = os.getenv("PROCESSED_DIR", "/data/processed")
FAILED_DIR = os.getenv("FAILED_DIR", "/data/failed")

TARGET_FILE = os.getenv("TARGET_FILE")


def move_file(input_path: Path, target_dir: str) -> None:
    target_path = Path(target_dir) / input_path.name
    target_path.parent.mkdir(parents=True, exist_ok=True)

    if target_path.exists():
        target_path = target_path.with_name(
            f"{target_path.stem}_{int(input_path.stat().st_mtime)}{target_path.suffix}"
        )

    shutil.move(str(input_path), str(target_path))
    print(f"moved file: {input_path} -> {target_path}")


def write_error_log(
    input_path: Path,
    error: Exception,
) -> None:

    error_path = Path(FAILED_DIR) / (
        f"{input_path.name}.error.log"
    )

    error_path.parent.mkdir(parents=True, exist_ok=True)

    error_message = (
        f"file: {input_path.name}\n"
        f"error: {str(error)}\n\n"
        f"{traceback.format_exc()}"
    )

    error_path.write_text(
        error_message,
        encoding="utf-8",
    )

    print(
        f"wrote error log: "
        f"{error_path}"
    )


def process_file(client, input_path: Path) -> bool:
    checksum = calculate_checksum(input_path)

    with manifest_lock():
        manifest = load_manifest(client, RAW_BUCKET)

        if is_already_processed(manifest, checksum):
            print(f"skip already processed checksum: {input_path.name}")
            move_file(input_path, PROCESSED_DIR)
            return False

        manifest = mark_processing(
            manifest=manifest,
            file_path=input_path,
            checksum=checksum,
        )

        save_manifest(client, RAW_BUCKET, manifest)

    raw_object_key = upload_raw_file(
        client=client,
        bucket=RAW_BUCKET,
        input_file=str(input_path),
        source=SOURCE_NAME,
        file_type=FILE_TYPE,
    )

    print(f"uploaded raw: {raw_object_key}")

    sheets = read_excel_sheets(str(input_path))

    normalized_frames = []

    for sheet_name, df in sheets.items():
        normalized_df = normalize_energy_sheet(df, sheet_name)
        normalized_frames.append(normalized_df)

        print(f"normalized: {sheet_name}, rows={len(normalized_df)}")

    result_df = pd.concat(normalized_frames, ignore_index=True)

    upload_normalized_partitions(
        client=client,
        bucket=NORMALIZED_BUCKET,
        df=result_df,
        source=SOURCE_NAME,
    )

    with manifest_lock():
        manifest = load_manifest(client, RAW_BUCKET)

        manifest = mark_processed(
            manifest=manifest,
            file_path=input_path,
            checksum=checksum,
            raw_key=raw_object_key,
        )

        save_manifest(client, RAW_BUCKET, manifest)

    move_file(input_path, PROCESSED_DIR)

    print(f"processed: {input_path.name}")

    return True


def get_excel_files(input_dir: Path) -> list[Path]:
    if TARGET_FILE:
        target_path = input_dir / TARGET_FILE

        if not target_path.exists():
            raise FileNotFoundError(f"target file not found: {target_path}")

        return [target_path]

    return sorted(input_dir.glob("*.xlsx"))


def main() -> None:
    input_dir = Path(INPUT_DIR)

    if not input_dir.exists():
        raise FileNotFoundError(f"input dir not found: {input_dir}")

    excel_files = get_excel_files(input_dir)

    if not excel_files:
        print(f"no xlsx files found: {input_dir}")
        sys.exit(99)

    client = get_minio_client()

    ensure_bucket(client, RAW_BUCKET)
    ensure_bucket(client, NORMALIZED_BUCKET)

    print(f"found {len(excel_files)} xlsx files")

    processed_count = 0

    for input_path in excel_files:
        try:
            processed = process_file(client, input_path)

            if processed:
                processed_count += 1

        except Exception as e:
            print(
                f"failed processing file: "
                f"{input_path.name}, "
                f"error={e}"
            )

            try:
                checksum = calculate_checksum(input_path)

                with manifest_lock():
                    manifest = load_manifest(client, RAW_BUCKET)
                    manifest = mark_failed(
                        manifest=manifest,
                        file_path=input_path,
                        checksum=checksum,
                        error=e,
                    )
                    save_manifest(client, RAW_BUCKET, manifest)

            except Exception as manifest_error:
                print(
                    f"failed to update manifest failure status: "
                    f"{manifest_error}"
                )

            write_error_log(
                input_path,
                e,
            )

            move_file(
                input_path,
                FAILED_DIR,
            )

            raise

    if processed_count == 0:
        print("no new files processed")
        sys.exit(99)

    print(f"reb excel directory ingest done. processed_count={processed_count}")


if __name__ == "__main__":
    main()

