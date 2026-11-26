import duckdb
from pathlib import Path

RAW_DIR = Path("data/raw")
con = duckdb.connect("olist.duckdb")

tables = {
    "raw_orders": "olist_orders_dataset.csv",
    "raw_order_items": "olist_order_items_dataset.csv",
    "raw_customers": "olist_customers_dataset.csv",
    "raw_products": "olist_products_dataset.csv",
    "raw_reviews": "olist_order_reviews_dataset.csv",
    "raw_payments": "olist_order_payments_dataset.csv",
    "raw_sellers": "olist_sellers_dataset.csv",
    "raw_geolocation": "olist_geolocation_dataset.csv",
    "raw_category_translation": "product_category_name_translation.csv",
}

for table_name, filename in tables.items():
    csv_path = RAW_DIR / filename
    con.execute(f"""
        CREATE OR REPLACE TABLE {table_name} AS
        SELECT * FROM read_csv_auto('{csv_path}', header=True);
    """)
    count = con.execute(f"SELECT COUNT(*) FROM {table_name}").fetchone()[0]
    print(f"Loaded {table_name:<25} -> {count:,} rows")

con.close()
