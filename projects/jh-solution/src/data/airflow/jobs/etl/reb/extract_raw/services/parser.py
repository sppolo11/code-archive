import pandas as pd


def read_excel_sheets(input_file: str) -> dict[str, pd.DataFrame]:
    sheets = pd.read_excel(
        input_file,
        sheet_name=None,
        dtype=str,
        engine="openpyxl",
    )

    print(f"found sheets: {list(sheets.keys())}")
    return sheets
