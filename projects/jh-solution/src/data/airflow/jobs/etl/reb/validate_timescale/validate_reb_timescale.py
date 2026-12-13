import os
import sys

import psycopg2


TIMESCALE_HOST = os.getenv("TIMESCALE_HOST", "cngp_tsdb")
TIMESCALE_PORT = int(os.getenv("TIMESCALE_PORT", "5432"))
TIMESCALE_DB = os.getenv("TIMESCALE_DB", "cngp_ts")
TIMESCALE_USER = os.getenv("TIMESCALE_USER", "cngp")
TIMESCALE_PASSWORD = os.getenv("TIMESCALE_PASSWORD", "cngp")
DB_SCHEMA = os.getenv("DB_SCHEMA", "ts")

MIN_BLDG_ROWS = int(os.getenv("MIN_BLDG_ROWS", "1"))
MIN_BJDONG_ROWS = int(os.getenv("MIN_BJDONG_ROWS", "1"))


TABLES = {
    "stg_bldg": f"{DB_SCHEMA}.stg_reb_bldg_energy_usage",
    "stg_bjdong": f"{DB_SCHEMA}.stg_reb_bjdong_energy_usage",
    "bldg_master": f"{DB_SCHEMA}.tb_reb_bldg_info",
    "bjdong_master": f"{DB_SCHEMA}.tb_reb_bjdong_info",
    "bldg_fact": f"{DB_SCHEMA}.ts_reb_bldg_engy_usqty",
    "bjdong_fact": f"{DB_SCHEMA}.ts_reb_bjdong_engy_usqty",
}


def get_conn():
    return psycopg2.connect(
        host=TIMESCALE_HOST,
        port=TIMESCALE_PORT,
        dbname=TIMESCALE_DB,
        user=TIMESCALE_USER,
        password=TIMESCALE_PASSWORD,
    )


def fetch_one(cur, sql: str):
    cur.execute(sql)
    return cur.fetchone()[0]


def fail(errors: list[str]):
    print("========== REB VALIDATION FAILED ==========")
    for error in errors:
        print(f"- {error}")
    sys.exit(1)


def main():
    errors = []

    print("========== REB Timescale Validation ==========")
    print(f"db={TIMESCALE_DB}")
    print(f"schema={DB_SCHEMA}")
    print(f"tables={TABLES}")

    with get_conn() as conn:
        with conn.cursor() as cur:
            bldg_count = fetch_one(
                cur,
                f"SELECT COUNT(*) FROM {TABLES['bldg_fact']}",
            )
            bjdong_count = fetch_one(
                cur,
                f"SELECT COUNT(*) FROM {TABLES['bjdong_fact']}",
            )

            bldg_master_count = fetch_one(
                cur,
                f"SELECT COUNT(*) FROM {TABLES['bldg_master']}",
            )
            bjdong_master_count = fetch_one(
                cur,
                f"SELECT COUNT(*) FROM {TABLES['bjdong_master']}",
            )

            bldg_null_count = fetch_one(
                cur,
                f"""
                SELECT COUNT(*)
                FROM {TABLES['bldg_fact']}
                WHERE bldg_info_id IS NULL
                   OR engy_src_cd IS NULL
                   OR msrmt_dt IS NULL
                """,
            )

            bjdong_null_count = fetch_one(
                cur,
                f"""
                SELECT COUNT(*)
                FROM {TABLES['bjdong_fact']}
                WHERE bjdong_info_id IS NULL
                   OR engy_src_cd IS NULL
                   OR msrmt_dt IS NULL
                """,
            )

            bldg_duplicate_count = fetch_one(
                cur,
                f"""
                SELECT COALESCE(SUM(cnt - 1), 0)
                FROM (
                    SELECT bldg_info_id, engy_src_cd, msrmt_dt, COUNT(*) AS cnt
                    FROM {TABLES['bldg_fact']}
                    GROUP BY bldg_info_id, engy_src_cd, msrmt_dt
                    HAVING COUNT(*) > 1
                ) d
                """,
            )

            bjdong_duplicate_count = fetch_one(
                cur,
                f"""
                SELECT COALESCE(SUM(cnt - 1), 0)
                FROM (
                    SELECT bjdong_info_id, engy_src_cd, msrmt_dt, COUNT(*) AS cnt
                    FROM {TABLES['bjdong_fact']}
                    GROUP BY bjdong_info_id, engy_src_cd, msrmt_dt
                    HAVING COUNT(*) > 1
                ) d
                """,
            )

            print("========== Counts ==========")
            print(f"bldg_fact_count={bldg_count}")
            print(f"bjdong_fact_count={bjdong_count}")
            print(f"bldg_master_count={bldg_master_count}")
            print(f"bjdong_master_count={bjdong_master_count}")
            print(f"bldg_null_count={bldg_null_count}")
            print(f"bjdong_null_count={bjdong_null_count}")
            print(f"bldg_duplicate_count={bldg_duplicate_count}")
            print(f"bjdong_duplicate_count={bjdong_duplicate_count}")

            if bldg_count < MIN_BLDG_ROWS:
                errors.append(f"building fact rows too small: {bldg_count} < {MIN_BLDG_ROWS}")

            if bjdong_count < MIN_BJDONG_ROWS:
                errors.append(f"bjdong fact rows too small: {bjdong_count} < {MIN_BJDONG_ROWS}")

            if bldg_master_count == 0:
                errors.append("building master table is empty")

            if bjdong_master_count == 0:
                errors.append("bjdong master table is empty")

            if bldg_null_count > 0:
                errors.append(f"building fact required null rows found: {bldg_null_count}")

            if bjdong_null_count > 0:
                errors.append(f"bjdong fact required null rows found: {bjdong_null_count}")

            if bldg_duplicate_count > 0:
                errors.append(f"building duplicate PK rows found: {bldg_duplicate_count}")

            if bjdong_duplicate_count > 0:
                errors.append(f"bjdong duplicate PK rows found: {bjdong_duplicate_count}")

    if errors:
        fail(errors)

    print("========== REB VALIDATION SUCCESS ==========")


if __name__ == "__main__":
    main()
