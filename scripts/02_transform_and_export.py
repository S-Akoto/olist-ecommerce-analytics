import duckdb
from pathlib import Path

OUT_DIR = Path("data/curated")
con = duckdb.connect("olist.duckdb")

with open("sql/02_star_schema.sql", "r") as f:
    con.execute(f.read())

# Automated Data-Quality Assertions
dup_check = con.execute("""
    SELECT COUNT(*) - COUNT(DISTINCT order_id || '-' || order_item_id)
    FROM fct_order_items
""").fetchone()[0]
assert dup_check == 0, f"Primary key violation: {dup_check} duplicate order-items found!"

cust_check = con.execute("""
    SELECT COUNT(*) - COUNT(DISTINCT customer_unique_id)
    FROM dim_customers_rfm
""").fetchone()[0]
assert cust_check == 0, "Duplicate customers found in RFM dimension!"

print("All SQL data-quality tests passed!\n")

# Print quick executive summary for your README & Tableau verification
print("--- RFM Segment Summary ---")
print(con.execute("""
    SELECT rfm_segment,
           COUNT(*) AS customers,
           ROUND(AVG(monetary_value), 2) AS avg_spend,
           ROUND(AVG(frequency), 2) AS avg_orders
    FROM dim_customers_rfm
    GROUP BY 1
    ORDER BY 2 DESC
""").df())

print("\n--- SLA Delay vs. Review Score ---")
print(con.execute("""
    SELECT sla_status,
           COUNT(DISTINCT order_id) AS orders,
           ROUND(AVG(review_score), 2) AS avg_review
    FROM fct_order_items
    WHERE order_status = 'delivered'
    GROUP BY 1
""").df())

# Export curated tables for Tableau
print("\n--- Exporting Tableau CSVs ---")
for table in ["fct_order_items", "dim_customers_rfm", "dim_products"]:
    out_path = OUT_DIR / f"{table}.csv"
    con.execute(f"COPY {table} TO '{out_path}' (HEADER, DELIMITER ',');")
    print(f"Exported {out_path}")

con.close()
