import os
from datetime import datetime
from zoneinfo import ZoneInfo

import psycopg2


KST = ZoneInfo("Asia/Seoul")

OBS_BASE_DATE = os.getenv("OBS_BASE_DATE") or os.getenv("BASE_DATE") or datetime.now(KST).strftime("%Y%m%d")
OBS_BASE_TIME = os.getenv("OBS_BASE_TIME") or os.getenv("BASE_TIME") or datetime.now(KST).strftime("%H00")

TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "cngp_tsdb-test")
TIMESCALE_PORT = os.getenv("TIMESCALE_PORT", "5432")
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")
DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

LOCATION_TABLE = f"{DB_SCHEMA}.tb_weather_location"
WEATHER_TABLE = f"{DB_SCHEMA}.ts_weather_kma_ultra_srt_ncst"

EXPECTED_LOCATION_COUNT = int(os.getenv("EXPECTED_LOCATION_COUNT", "4"))
MAX_NULL_RATIO = float(os.getenv("MAX_NULL_RATIO", "0.05"))


def target_dt_naive() -> datetime:
    return datetime.strptime(f"{OBS_BASE_DATE}{OBS_BASE_TIME}", "%Y%m%d%H%M")


def conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def main():
    target_dt = target_dt_naive()
    failures = []

    print("========== Weather Timescale Validation ==========")
    print(f"weather_table={WEATHER_TABLE}")
    print(f"location_table={LOCATION_TABLE}")
    print(f"obs_base_date={OBS_BASE_DATE}")
    print(f"obs_base_time={OBS_BASE_TIME}")
    print(f"target_msrmt_dt={target_dt}")

    with conn() as connection:
        with connection.cursor() as cur:
            cur.execute(
                f"""
                SELECT
                    l.location_code,
                    l.id AS weather_location_id,
                    w.msrmt_dt,
                    w.temp,
                    w.humidity,
                    w.rainfall_1h,
                    w.precip_type,
                    w.wind_speed,
                    w.wind_direction,
                    w.wind_u,
                    w.wind_v
                FROM {LOCATION_TABLE} l
                LEFT JOIN {WEATHER_TABLE} w
                  ON w.weather_location_id = l.id
                 AND w.msrmt_dt = %s
                ORDER BY l.id
                """,
                (target_dt,),
            )
            rows = cur.fetchall()

            print("========== Location Rows ==========")
            loaded_location_count = 0
            null_required_count = 0

            for row in rows:
                (
                    location_code,
                    weather_location_id,
                    msrmt_dt,
                    temp,
                    humidity,
                    rainfall_1h,
                    precip_type,
                    wind_speed,
                    wind_direction,
                    wind_u,
                    wind_v,
                ) = row

                print(
                    f"location_code={location_code}, "
                    f"weather_location_id={weather_location_id}, "
                    f"msrmt_dt={msrmt_dt}, temp={temp}, humidity={humidity}"
                )

                if msrmt_dt is None:
                    failures.append(
                        f"missing observation: location_code={location_code}, "
                        f"weather_location_id={weather_location_id}, target_dt={target_dt}"
                    )
                    continue

                loaded_location_count += 1

                if temp is None or humidity is None:
                    null_required_count += 1

            print(f"loaded_location_count={loaded_location_count}")
            if loaded_location_count != EXPECTED_LOCATION_COUNT:
                failures.append(
                    f"location count mismatch: expected={EXPECTED_LOCATION_COUNT}, actual={loaded_location_count}"
                )

            null_ratio = null_required_count / loaded_location_count if loaded_location_count else 1.0
            print(f"null_required_count={null_required_count}")
            print(f"null_required_ratio={null_ratio:.4f}")
            if null_ratio > MAX_NULL_RATIO:
                failures.append(f"null ratio too high: max={MAX_NULL_RATIO}, actual={null_ratio:.4f}")

            cur.execute(
                f"""
                SELECT COALESCE(SUM(cnt - 1), 0)
                FROM (
                    SELECT weather_location_id, msrmt_dt, COUNT(*) AS cnt
                    FROM {WEATHER_TABLE}
                    WHERE msrmt_dt = %s
                    GROUP BY weather_location_id, msrmt_dt
                    HAVING COUNT(*) > 1
                ) d
                """,
                (target_dt,),
            )
            duplicate_count = cur.fetchone()[0]
            print(f"duplicate_count={duplicate_count}")
            if duplicate_count > 0:
                failures.append(f"duplicate rows found: {duplicate_count}")

    if failures:
        print("========== VALIDATION FAILED ==========")
        for failure in failures:
            print(f"- {failure}")
        raise RuntimeError("; ".join(failures))

    print("========== VALIDATION SUCCESS ==========")


if __name__ == "__main__":
    main()
