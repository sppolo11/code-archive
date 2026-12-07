import hashlib
import json
import os
import shutil
import sys
import tempfile
import traceback
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

from minio import Minio
from minio.error import S3Error


MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "minio:9000").replace("http://", "").replace("https://", "")
MINIO_SECURE = os.getenv("MINIO_SECURE", "false").lower() == "true"
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "admin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "admin")

RAW_BUCKET = os.getenv("RAW_BUCKET", "raw-data")
SOURCE_NAME = os.getenv("SOURCE_NAME", "reb")
FILE_TYPE = os.getenv("FILE_TYPE", "xlsx")

INPUT_DIR = os.getenv("INPUT_DIR", "/data/lake/raw/reb/xlsx")
PROCESSED_DIR = os.getenv("PROCESSED_DIR", "/data/lake/processed/reb/xlsx")
FAILED_DIR = os.getenv("FAILED_DIR", "/data/lake/failed/reb/xlsx")
TARGET_FILE = os.getenv("TARGET_FILE")

MANIFEST_KEY = os.getenv("REB_EXTRACT_MANIFEST_KEY", "reb/xlsx/_metadata/extract_manifest.json")


def get_client() -> Minio:
    return Minio(
        MINIO_ENDPOINT,
        access_key=MINIO_ACCESS_KEY,
        secret_key=MINIO_SECRET_KEY,
        secure=MINIO_SECURE,
    )


def ensure_bucket(client: Minio, bucket: str) -> None:
    if not client.bucket_exists(bucket):
        client.make_bucket(bucket)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def raw_key(filename: str) -> str:
    now = datetime.now(timezone.utc).astimezone()
    # Weather job과 동일하게 bucket 아래 첫 경로를 도메인명으로 둔다.
    # 예: s3://raw-data/reb/xlsx/ingest_date=20260529/file.xlsx
    return (
        f"{SOURCE_NAME}/"
        f"{FILE_TYPE}/"
        f"ingest_date={now:%Y%m%d}/"
        f"{filename}"
    )


def load_manifest(client: Minio) -> dict:
    try:
        obj = client.get_object(RAW_BUCKET, MANIFEST_KEY)
        try:
            return json.loads(obj.read().decode("utf-8"))
        finally:
            obj.close()
            obj.release_conn()
    except S3Error as e:
        if e.code in ("NoSuchKey", "NoSuchObject"):
            return {}
        raise


def save_manifest(client: Minio, manifest: dict) -> None:
    payload = json.dumps(manifest, ensure_ascii=False, indent=2)
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as f:
        f.write(payload)
        tmp = f.name
    try:
        client.fput_object(RAW_BUCKET, MANIFEST_KEY, tmp)
    finally:
        Path(tmp).unlink(missing_ok=True)


def move_file(src: Path, dst_dir: str) -> None:
    dst_dir_path = Path(dst_dir)
    dst_dir_path.mkdir(parents=True, exist_ok=True)
    dst = dst_dir_path / src.name
    if dst.exists():
        dst = dst.with_name(f"{dst.stem}_{int(datetime.now().timestamp())}{dst.suffix}")
    shutil.move(str(src), str(dst))
    print(f"moved: {src} -> {dst}")


def write_error(path: Path, error: Exception) -> None:
    error_dir = Path(FAILED_DIR)
    error_dir.mkdir(parents=True, exist_ok=True)
    error_path = error_dir / f"{path.name}.error.log"
    error_path.write_text(
        f"file={path}\nerror={error}\n\n{traceback.format_exc()}",
        encoding="utf-8",
    )
    print(f"wrote error log: {error_path}")


def get_targets() -> list[Path]:
    input_dir = Path(INPUT_DIR)
    if not input_dir.exists():
        raise FileNotFoundError(f"INPUT_DIR not found: {input_dir}")
    if TARGET_FILE:
        p = input_dir / TARGET_FILE
        if not p.exists():
            raise FileNotFoundError(f"TARGET_FILE not found: {p}")
        return [p]
    return sorted(input_dir.glob("*.xlsx"))


def extract_one(client: Minio, path: Path) -> None:
    checksum = sha256_file(path)
    manifest = load_manifest(client)
    prev = manifest.get(path.name)

    if prev and prev.get("checksum") == checksum and prev.get("status") == "success":
        print(f"already extracted: {path.name}, raw_key={prev.get('raw_key')}")
        move_file(path, PROCESSED_DIR)
        return

    key = raw_key(path.name)
    print(f"upload raw: {path} -> s3://{RAW_BUCKET}/{key}")
    client.fput_object(RAW_BUCKET, key, str(path))

    manifest[path.name] = {
        "status": "success",
        "checksum": checksum,
        "file_size": path.stat().st_size,
        "raw_bucket": RAW_BUCKET,
        "raw_key": key,
        "extracted_at": datetime.now(timezone.utc).isoformat(),
    }
    save_manifest(client, manifest)
    move_file(path, PROCESSED_DIR)


def main() -> None:
    targets = get_targets()
    if not targets:
        print(f"no xlsx files found: {INPUT_DIR}")
        sys.exit(99)

    client = get_client()
    ensure_bucket(client, RAW_BUCKET)

    failed = 0
    for path in targets:
        try:
            extract_one(client, path)
        except Exception as e:
            failed += 1
            print(f"extract failed: {path.name}, error={e}")
            write_error(path, e)
            try:
                move_file(path, FAILED_DIR)
            except Exception:
                pass

    if failed:
        raise RuntimeError(f"extract failed_count={failed}")

    print("[EXTRACT_SUCCESS] REB raw extract completed")


if __name__ == "__main__":
    main()

