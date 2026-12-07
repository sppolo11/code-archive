def raw_key(
    source: str,
    file_type: str,
    ingest_year: str,
    ingest_month: str,
    ingest_day: str,
    filename: str,
) -> str:
    return (
        f"source={source}/"
        f"file_type={file_type}/"
        f"ingest_year={ingest_year}/"
        f"ingest_month={ingest_month}/"
        f"ingest_day={ingest_day}/"
        f"{filename}"
    )


def normalized_key(source: str, year: str, month: str, filename: str) -> str:
    return (
        f"source={source}/"
        f"year={year}/"
        f"month={month}/"
        f"{filename}"
    )
