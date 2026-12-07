import json
import os
import time
from datetime import datetime
from io import BytesIO
from urllib.parse import unquote
from zoneinfo import ZoneInfo

import requests
from minio import Minio


KST = ZoneInfo("Asia/Seoul")

DOMAIN_NAME = "weather-kma"
DATASET_NAME = os.getenv("DATASET_NAME", "ultra-srt-ncst")

KMA_API_KEY = unquote(os.getenv("KMA_API_KEY", ""))

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000").strip()
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY")
RAW_BUCKET = os.getenv("RAW_BUCKET", "raw-data")

# 의미: Airflow 실행 시간이 아니라 수집 대상 관측 시각.
# 예: 18:00 실행 -> OBS_BASE_TIME=1700
OBS_BASE_DATE = os.getenv("OBS_BASE_DATE") or os.getenv("BASE_DATE") or datetime.now(KST).strftime("%Y%m%d")
OBS_BASE_TIME = os.getenv("OBS_BASE_TIME") or os.getenv("BASE_TIME") or datetime.now(KST).strftime("%H00")

EXPECTED_LOCATION_COUNT = int(os.getenv("EXPECTED_LOCATION_COUNT", "4"))
MAX_RETRIES = int(os.getenv("KMA_MAX_RETRIES", "3"))
RETRY_SLEEP_SECONDS = int(os.getenv("KMA_RETRY_SLEEP_SECONDS", "30"))

KMA_URL = "http://apis.data.go.kr/1360000/VilageFcstInfoService_2.0/getUltraSrtNcst"

LOCATIONS = [
    {"location_code": "suwon_jangan", "sido_nm": "경기도", "sigungu_nm": "수원시 장안구", "nx": "60", "ny": "122"},
    {"location_code": "suwon_gwonseon", "sido_nm": "경기도", "sigungu_nm": "수원시 권선구", "nx": "60", "ny": "120"},
    {"location_code": "suwon_paldal", "sido_nm": "경기도", "sigungu_nm": "수원시 팔달구", "nx": "61", "ny": "121"},
    {"location_code": "suwon_yeongtong", "sido_nm": "경기도", "sigungu_nm": "수원시 영통구", "nx": "61", "ny": "120"},
]


def minio_client():
    endpoint = MINIO_ENDPOINT.replace("http://", "").replace("https://", "").strip()
    secure = MINIO_ENDPOINT.startswith("https://")
    return Minio(endpoint, access_key=MINIO_ACCESS_KEY, secret_key=MINIO_SECRET_KEY, secure=secure)


def ensure_bucket(client, bucket):
    if not client.bucket_exists(bucket):
        client.make_bucket(bucket)


def put_json(client, bucket_name, object_name, payload):
    body = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")
    client.put_object(bucket_name, object_name, BytesIO(body), len(body), content_type="application/json")


def extract_items(payload):
    items = payload.get("response", {}).get("body", {}).get("items", {}).get("item", [])
    if isinstance(items, dict):
        return [items]
    return items or []


def call_kma_api(loc):
    params = {
        "serviceKey": KMA_API_KEY,
        "pageNo": "1",
        "numOfRows": "1000",
        "dataType": "JSON",
        "base_date": OBS_BASE_DATE,
        "base_time": OBS_BASE_TIME,
        "nx": loc["nx"],
        "ny": loc["ny"],
    }

    last_error = None

    for attempt in range(1, MAX_RETRIES + 1):
        try:
            print(f"call kma api attempt={attempt}: {loc['location_code']} {OBS_BASE_DATE} {OBS_BASE_TIME}")
            response = requests.get(KMA_URL, params=params, timeout=30)
            print(f"status_code={response.status_code}")
            print(response.text[:500])

            if response.status_code == 429:
                last_error = RuntimeError("KMA rate limited: 429")
                time.sleep(RETRY_SLEEP_SECONDS * attempt)
                continue

            response.raise_for_status()
            payload = response.json()

            result_code = payload.get("response", {}).get("header", {}).get("resultCode")
            if result_code != "00":
                last_error = RuntimeError(f"KMA API failed resultCode={result_code}, payload={payload}")
                time.sleep(RETRY_SLEEP_SECONDS * attempt)
                continue

            items = extract_items(payload)
            if not items:
                last_error = RuntimeError(f"KMA API returned empty items: location={loc['location_code']}, payload={payload}")
                time.sleep(RETRY_SLEEP_SECONDS * attempt)
                continue

            return payload

        except Exception as exc:
            last_error = exc
            print(f"retryable error: {loc['location_code']} - {exc}")
            time.sleep(RETRY_SLEEP_SECONDS * attempt)

    raise RuntimeError(f"KMA API retry exceeded: location={loc['location_code']}, last_error={last_error}")


def main():
    if not KMA_API_KEY:
        raise ValueError("KMA_API_KEY is required")

    client = minio_client()
    ensure_bucket(client, RAW_BUCKET)

    uploaded_locations = []
    failed_locations = []

    raw_prefix = f"{DOMAIN_NAME}/{DATASET_NAME}/base_date={OBS_BASE_DATE}/base_time={OBS_BASE_TIME}/"

    for loc in LOCATIONS:
        try:
            payload = call_kma_api(loc)
            payload["_meta"] = {
                "provider": "kma",
                "dataset": DATASET_NAME,
                **loc,
                "base_date": OBS_BASE_DATE,
                "base_time": OBS_BASE_TIME,
                "fetched_at": datetime.now(KST).isoformat(),
            }

            object_name = f"{raw_prefix}{loc['location_code']}.json"
            put_json(client, RAW_BUCKET, object_name, payload)
            uploaded_locations.append(loc["location_code"])
            print(f"uploaded: s3://{RAW_BUCKET}/{object_name}")
            time.sleep(1)

        except Exception as exc:
            print(f"failed: {loc['location_code']} - {exc}")
            failed_locations.append({"location_code": loc["location_code"], "error": str(exc)})

    metadata = {
        "provider": "kma",
        "dataset": DATASET_NAME,
        "base_date": OBS_BASE_DATE,
        "base_time": OBS_BASE_TIME,
        "request_count": len(LOCATIONS),
        "success_count": len(uploaded_locations),
        "failed_count": len(failed_locations),
        "locations": uploaded_locations,
        "failed_locations": failed_locations,
        "raw_prefix": raw_prefix,
        "status": "success" if not failed_locations else "failed",
        "processed_at": datetime.now(KST).isoformat(),
    }

    metadata_object_name = f"{DOMAIN_NAME}/{DATASET_NAME}/_metadata/{OBS_BASE_DATE}_{OBS_BASE_TIME}.json"
    put_json(client, RAW_BUCKET, metadata_object_name, metadata)
    print(f"uploaded metadata: s3://{RAW_BUCKET}/{metadata_object_name}")

    if failed_locations:
        raise RuntimeError(f"some locations failed: {failed_locations}")

    if len(uploaded_locations) != EXPECTED_LOCATION_COUNT:
        raise RuntimeError(f"location upload count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={len(uploaded_locations)}")

    print("extract weather raw done")


if __name__ == "__main__":
    main()
