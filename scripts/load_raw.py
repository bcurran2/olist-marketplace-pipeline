"""
Load the Olist CSV files from data/raw into DuckDB as raw tables.

Every column is loaded as text (VARCHAR). Converting to proper types (dates, numbers) happens later in the
dbt staging models.

"""

from pathlib import Path

import duckdb

PROJECT_DIR = Path(__file__).resolve().parent.parent
RAW_DIR = PROJECT_DIR / "data" / "raw"
DB_PATH = PROJECT_DIR / "olist.duckdb"


def table_name_for(csv_path: Path) -> str:
    """olist_orders_dataset.csv -> orders; other files keep their name."""
    name = csv_path.stem
    name = name.removeprefix("olist_")
    name = name.removesuffix("_dataset")
    return name


def main() -> None:
    csv_files = sorted(RAW_DIR.glob("*.csv"))
    if not csv_files:
        raise SystemExit(f"No CSV files found in {RAW_DIR}. Run the Kaggle download first.")

    con = duckdb.connect(str(DB_PATH))
    con.execute("CREATE SCHEMA IF NOT EXISTS raw")

    for csv_path in csv_files:
        table = table_name_for(csv_path)
        con.execute(
            f"CREATE OR REPLACE TABLE raw.{table} AS "
            f"SELECT * FROM read_csv('{csv_path.as_posix()}', header = true, all_varchar = true)"
        )
        row_count = con.execute(f"SELECT COUNT(*) FROM raw.{table}").fetchone()[0]
        print(f"raw.{table:<36} {row_count:>10,} rows")

    con.close()


if __name__ == "__main__":
    main()