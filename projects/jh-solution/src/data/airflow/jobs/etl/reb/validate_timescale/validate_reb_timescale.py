import os
from datetime import datetime, timedelta, timezone

import psycopg2


TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "tsdb")
TIMESCALE_PORT = int(os.getenv("TIMESCALE_PORT", "5432"))
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")
DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

BLDG_INFO_TABLE = f"{DB_SCHEMA}.tb_reb_bldg_info"
BJDONG_INFO_TABLE = f"{DB_SCHEMA}.tb_reb_bjdong_info"
BLDG_USAGE_TABLE = f"{DB_SCHEMA}.ts_reb_bldg_engy_usqty"
BJDONG_USAGE_TABLE = f"{DB_SCHEMA}.ts_reb_bjdong_engy_usqty"

MIN_BLDG_USAGE_ROWS = int(os.getenv("MIN_BLDG_USAGE_ROWS", "1"))
MIN_BJDONG_USAGE_ROWS = int(os.getenv("MIN_BJDONG_USAGE_ROWS", "1"))
MAX_NULL_RATIO = float(os.getenv("MAX_NULL_RATIO", "0.05"))
MAX_DATA_AGE_DAYS = int(os.getenv("MAX_DATA_AGE_DAYS", "800"))


def get_conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def fetch_one(cur, sql: str, params=None):
    cur.execute(sql, params or ())
    return cur.fetchone()


def main() -> None:
    failures = []
    print("========== REB Timescale Validation ==========")
    print(f"building table={BLDG_USAGE_TABLE}")
    print(f"bjdong table={BJDONG_USAGE_TABLE}")

    with get_conn() as conn:
        with conn.cursor() as cur:
            bldg_count, bldg_min_dt, bldg_max_dt, bldg_null_count = fetch_one(cur, f"""
                SELECT COUNT(*), MIN(msrmt_dt), MAX(msrmt_dt),
                       COUNT(*) FILTER (WHERE bldg_info_id IS NULL OR engy_src_cd IS NULL OR msrmt_dt IS NULL OR msrmt_val IS NULL)
                FROM {BLDG_USAGE_TABLE}
            """)

            bjdong_count, bjdong_min_dt, bjdong_max_dt, bjdong_null_count = fetch_one(cur, f"""
                SELECT COUNT(*), MIN(msrmt_dt), MAX(msrmt_dt),
                       COUNT(*) FILTER (WHERE bjdong_info_id IS NULL OR engy_src_cd IS NULL OR msrmt_dt IS NULL OR msrmt_val IS NULL)
                FROM {BJDONG_USAGE_TABLE}
            """)

            print(f"bldg_count={bldg_count}, min={bldg_min_dt}, max={bldg_max_dt}, null_count={bldg_null_count}")
            print(f"bjdong_count={bjdong_count}, min={bjdong_min_dt}, max={bjdong_max_dt}, null_count={bjdong_null_count}")

            if bldg_count < MIN_BLDG_USAGE_ROWS:
                failures.append(f"building usage rows too small: {bldg_count} < {MIN_BLDG_USAGE_ROWS}")
            if bjdong_count < MIN_BJDONG_USAGE_ROWS:
                failures.append(f"bjdong usage rows too small: {bjdong_count} < {MIN_BJDONG_USAGE_ROWS}")

            if bldg_count and (bldg_null_count / bldg_count) > MAX_NULL_RATIO:
                failures.append(f"building null ratio too high: {bldg_null_count / bldg_count:.4f} > {MAX_NULL_RATIO}")
            if bjdong_count and (bjdong_null_count / bjdong_count) > MAX_NULL_RATIO:
                failures.append(f"bjdong null ratio too high: {bjdong_null_count / bjdong_count:.4f} > {MAX_NULL_RATIO}")

            stale_threshold = datetime.now(timezone.utc) - timedelta(days=MAX_DATA_AGE_DAYS)
            if bldg_max_dt and bldg_max_dt < stale_threshold:
                failures.append(f"building data stale: max={bldg_max_dt}, threshold={stale_threshold}")
            if bjdong_max_dt and bjdong_max_dt < stale_threshold:
                failures.append(f"bjdong data stale: max={bjdong_max_dt}, threshold={stale_threshold}")

            bldg_dup = fetch_one(cur, f"""
                SELECT COALESCE(SUM(cnt - 1), 0)
                FROM (
                    SELECT bldg_info_id, engy_src_cd, msrmt_dt, COUNT(*) AS cnt
                    FROM {BLDG_USAGE_TABLE}
                    GROUP BY bldg_info_id, engy_src_cd, msrmt_dt
                    HAVING COUNT(*) > 1
                ) d
            """)[0]

            bjdong_dup = fetch_one(cur, f"""
                SELECT COALESCE(SUM(cnt - 1), 0)
                FROM (
                    SELECT bjdong_info_id, engy_src_cd, msrmt_dt, COUNT(*) AS cnt
                    FROM {BJDONG_USAGE_TABLE}
                    GROUP BY bjdong_info_id, engy_src_cd, msrmt_dt
                    HAVING COUNT(*) > 1
                ) d
            """)[0]

            print(f"bldg_duplicate_count={bldg_dup}")
            print(f"bjdong_duplicate_count={bjdong_dup}")

            if bldg_dup > 0:
                failures.append(f"building duplicate rows found: {bldg_dup}")
            if bjdong_dup > 0:
                failures.append(f"bjdong duplicate rows found: {bjdong_dup}")

            orphan_bldg = fetch_one(cur, f"""
                SELECT COUNT(*)
                FROM {BLDG_USAGE_TABLE} u
                LEFT JOIN {BLDG_INFO_TABLE} m ON m.id = u.bldg_info_id
                WHERE m.id IS NULL
            """)[0]
            orphan_bjdong = fetch_one(cur, f"""
                SELECT COUNT(*)
                FROM {BJDONG_USAGE_TABLE} u
                LEFT JOIN {BJDONG_INFO_TABLE} m ON m.id = u.bjdong_info_id
                WHERE m.id IS NULL
            """)[0]

            print(f"orphan_bldg_count={orphan_bldg}")
            print(f"orphan_bjdong_count={orphan_bjdong}")

            if orphan_bldg > 0:
                failures.append(f"building orphan FK rows found: {orphan_bldg}")
            if orphan_bjdong > 0:
                failures.append(f"bjdong orphan FK rows found: {orphan_bjdong}")

    if failures:
        print("========== VALIDATION FAILED ==========")
        for f in failures:
            print(f"- {f}")
        raise RuntimeError("; ".join(failures))

    print("[VALIDATION_SUCCESS] REB Timescale validation passed")


if __name__ == "__main__":
    main()
