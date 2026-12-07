import re
import pandas as pd


def parse_sheet_metadata(sheet_name: str) -> tuple[str, str]:
    upper = sheet_name.upper()

    if upper.startswith("JIBUN"):
        grain = "building"
    elif upper.startswith("BJDONG"):
        grain = "district"
    else:
        grain = "unknown"

    if "ELEC" in upper:
        energy_type = "electricity"
    elif "GAS" in upper:
        energy_type = "gas"
    elif "HEAT" in upper:
        energy_type = "heat"
    else:
        energy_type = "unknown"

    return grain, energy_type


def normalize_energy_sheet(df: pd.DataFrame, sheet_name: str) -> pd.DataFrame:
    df = df.dropna(how="all")

    monthly_cols = [
        col for col in df.columns
        if re.match(r"ENGY_USE_\d{6}$", str(col))
    ]

    if not monthly_cols:
        raise ValueError(f"{sheet_name}: ENGY_USE_YYYYMM 컬럼을 찾지 못했습니다.")

    id_cols = [col for col in df.columns if col not in monthly_cols]


    long_df = df.melt(
        id_vars=id_cols,
        value_vars=monthly_cols,
        var_name="energy_month",
        value_name="energy_use",
    )

    long_df["year"] = long_df["energy_month"].str.extract(r"ENGY_USE_(\d{4})\d{2}")
    long_df["month"] = long_df["energy_month"].str.extract(r"ENGY_USE_\d{4}(\d{2})")

    long_df = long_df.dropna(subset=["energy_use"])
    long_df = long_df[
        long_df["energy_use"].astype(str).str.strip() != ""
    ]

    grain, energy_type = parse_sheet_metadata(sheet_name)

    long_df["sheet_name"] = sheet_name
    long_df["grain"] = grain
    long_df["energy_type"] = energy_type

    long_df = long_df.drop(columns=["energy_month"])

    return long_df
