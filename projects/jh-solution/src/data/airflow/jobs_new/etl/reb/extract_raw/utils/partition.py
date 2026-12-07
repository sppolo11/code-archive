def raw_key(
    source: str,
    file_type: str,
    ingest_year: str,
    ingest_month: str,
    ingest_day: str,
    filename: str,
) -> str:
    ingest_date = f"{ingest_year}{ingest_month}{ingest_day}"

    return (
        f"{source}/"
        f"{file_type}/"
        f"ingest_date={ingest_date}/"
        f"{filename}"
    )


def normalized_key(source: str, year: str, month: str, filename: str) -> str:
    return (
        f"{source}/"
        f"energy/"
        f"year={year}/"
        f"month={month}/"
        f"{filename}"
    )
