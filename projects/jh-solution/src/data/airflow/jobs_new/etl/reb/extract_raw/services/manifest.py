import json
import os
import fcntl
import hashlib
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

from minio.error import S3Error


#MANIFEST_KEY = "_metadata/reb/excel/processed_files.json"
MANIFEST_KEY = "reb/xlsx/_metadata/processed_files.json"
MANIFEST_LOCK_FILE = os.getenv(
    "MANIFEST_LOCK_FILE",
    "/data/processed/processed_files.lock",
)


@contextmanager
def manifest_lock():
    lock_path = Path(MANIFEST_LOCK_FILE)
    lock_path.parent.mkdir(parents=True, exist_ok=True)

    with lock_path.open("w") as lock_file:
        print(f"waiting manifest lock: {lock_path}")
        fcntl.flock(lock_file, fcntl.LOCK_EX)

        try:
            print(f"acquired manifest lock: {lock_path}")
            yield
        finally:
            fcntl.flock(lock_file, fcntl.LOCK_UN)
            print(f"released manifest lock: {lock_path}")


def calculate_checksum(file_path: Path) -> str:
    sha256 = hashlib.sha256()

    with file_path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            sha256.update(chunk)

    return sha256.hexdigest()


def load_manifest(client, bucket: str) -> dict:
    try:
        response = client.get_object(bucket, MANIFEST_KEY)
        data = response.read().decode("utf-8")
        response.close()
        response.release_conn()
        return json.loads(data)
    except S3Error as e:
        if e.code in ("NoSuchKey", "NoSuchObject"):
            return {}
        raise


def save_manifest(client, bucket: str, manifest: dict) -> None:
    content = json.dumps(manifest, ensure_ascii=False, indent=2)

    with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as f:
        f.write(content)
        temp_path = f.name

    client.fput_object(bucket, MANIFEST_KEY, temp_path)
    Path(temp_path).unlink(missing_ok=True)


def is_already_processed(manifest: dict, checksum: str) -> bool:
    for _, info in manifest.items():
        if info.get("checksum") == checksum and info.get("status") == "success":
            return True

    return False


def mark_processing(
    manifest: dict,
    file_path: Path,
    checksum: str,
) -> dict:
    stat = file_path.stat()

    manifest[file_path.name] = {
        "checksum": checksum,
        "file_size": stat.st_size,
        "status": "processing",
        "started_at": datetime.now(timezone.utc).isoformat(),
    }

    return manifest


def mark_processed(
    manifest: dict,
    file_path: Path,
    checksum: str,
    raw_key: str,
) -> dict:
    stat = file_path.stat()

    manifest[file_path.name] = {
        "checksum": checksum,
        "file_size": stat.st_size,
        "status": "success",
        "raw_key": raw_key,
        "processed_at": datetime.now(timezone.utc).isoformat(),
    }

    return manifest


def mark_failed(
    manifest: dict,
    file_path: Path,
    checksum: str,
    error: Exception,
) -> dict:
    stat = file_path.stat()

    manifest[file_path.name] = {
        "checksum": checksum,
        "file_size": stat.st_size,
        "status": "failed",
        "error": str(error),
        "failed_at": datetime.now(timezone.utc).isoformat(),
    }

    return manifest

