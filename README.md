# Olist Marketplace Pipeline

[![dbt build](https://github.com/bcurran2/olist-marketplace-pipeline/actions/workflows/dbt-build.yml/badge.svg)](https://github.com/bcurran2/olist-marketplace-pipeline/actions/workflows/dbt-build.yml)

An analytics engineering project built with Python, DuckDB and dbt Core on the public Olist Brazilian e-commerce dataset (about 100,000 orders, 2016–2018).

The raw CSV files load into DuckDB as text. dbt then cleans, tests and models them into tables for orders, customers, sellers, products and category performance. Data problems found along the way are fixed in the models or flagged by warning tests, and both are listed below.

All money values are in **Brazilian reais (R$)**, not US dollars.

## Pipeline

```mermaid
flowchart TB
    subgraph ingest["Extract and load"]
        direction LR
        csv[("9 Olist CSV files<br/>Kaggle")] --> load["scripts/load_raw.py"] --> raw[("DuckDB<br/>raw schema")]
    end

    seeds["Seeds<br/>category translation<br/>corrections + supplement"]

    stg["Staging · 9 views<br/>orders · order_items · order_payments<br/>order_reviews · customers · sellers<br/>products · product_categories · geolocation"]

    intm["Intermediate<br/>int_order_reviews_latest<br/>int_zip_prefix_locations"]

    subgraph marts["Marts (tables)"]
        direction LR
        fct_orders --> dim_customers
        fct_orders --> dim_sellers
        fct_orders --> dim_products
        fct_orders --> mart_category_performance
        dim_products --> mart_category_performance
    end

    ingest --> stg
    seeds --> stg
    stg --> intm
    stg --> marts
    intm --> marts

    classDef src  fill:#e8eef7,stroke:#5b7bb2,color:#1f2328
    classDef seed fill:#f5eedf,stroke:#b08a4a,color:#1f2328
    classDef stgc fill:#ecf3ec,stroke:#6b8f6b,color:#1f2328
    classDef intc fill:#f1ecf5,stroke:#8a6fa8,color:#1f2328
    classDef mart fill:#fbeee3,stroke:#c07a3a,color:#1f2328

    class csv,load,raw src
    class seeds seed
    class stg stgc
    class intm intc
    class fct_orders,dim_customers,dim_sellers,dim_products,mart_category_performance mart
```

Full model-by-model lineage: run `dbt docs generate` then `dbt docs serve` and open the lineage graph.

## Tools

| Tool | Version | Used for |
|---|---|---|
| Python | 3.14.4 | Loading the raw files |
| DuckDB | 2.0.1 | Local database (single file, no server, no cloud cost) |
| dbt Core | 1.12.7 | Models, tests, seeds |
| dbt-duckdb | 1.11.1 | dbt adapter for DuckDB |
| Kaggle CLI | 2.2.5 | Downloading the dataset |

## How to run it

Needs Python 3 and a Kaggle API token ([Kaggle API docs](https://www.kaggle.com/docs/api)).

```bash
git clone https://github.com/bcurran2/olist-marketplace-pipeline.git
cd olist-marketplace-pipeline

python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# download the 9 CSV files into data/raw
kaggle datasets download -d olistbr/brazilian-ecommerce -p data/raw --unzip

# load them into olist.duckdb (schema "raw", every column as text)
python scripts/load_raw.py

# build every seed, model and test
dbt build

# redraw the README charts from the built tables
python scripts/make_charts.py
```

GitHub Actions runs these same steps on every push to `main` (see `.github/workflows/dbt-build.yml`).

The build ends with 5 warnings. Those are the data-quality warning tests described below, and they're expected.

To browse the tables: `duckdb -ui olist.duckdb` opens a browser UI at `localhost:4213`. Close it before running dbt again, because DuckDB allows only one writer at a time.

## Project structure

```
scripts/load_raw.py        loads data/raw/*.csv into DuckDB as raw text tables
scripts/make_charts.py     draws the README charts from the built tables
seeds/                     small hand-made CSVs (category translation fixes)
models/staging/            one model per source table: rename, cast types, clean text
models/intermediate/       reusable steps: latest review per order, one location per ZIP prefix
models/marts/              final tables for analysis
tests/                     custom tests (assert_ = must pass, warn_ = known data issues)
images/                    charts used in this README
.github/workflows/         GitHub Actions: download, load, dbt build on every push
```

### Final tables (marts)

| Table | One row per | What it holds |
|---|---|---|
| `fct_orders` | order | items, freight, payments, review score, delivery days, late flag |
| `dim_customers` | person (`customer_unique_id`) | order count, lifetime spend, return visits, days to first return |
| `dim_sellers` | seller | orders, revenue, late rate, average review, location |
| `dim_products` | product | category, size, weight, units sold, revenue |
| `mart_category_performance` | category | orders, revenue, average price, late rate, average review |

## Data problems found and how they're handled

| Problem | Handling |
|---|---|
| `customer_id` changes with every order; `customer_unique_id` is the actual person | Customer analysis uses `customer_unique_id` |
| 789 review IDs shared across several orders; 547 orders have more than one review | Kept the most recent review per order |
| Product columns misspelled in the source (`product_name_lenght`) | Renamed in staging |
| Product weights of 0 g | Set to null |
| 610 products have no category | Labeled `uncategorized` |
| 2 categories missing from Olist's translation file | Added by seed |
| 6 English category names misspelled or mistranslated by Olist (e.g. `costruction_tools_tools`, `security_and_services` for *seguros*, which means insurance) | Corrected by seed. Rows are labeled `olist_corrected`, and a test fails if a correction stops matching |
| Seller city names typed inconsistently (accents, `/sp`, ` - sp`, state codes) | Cleaned by rules. 7 unusable values filled from the ZIP prefix |
| Geolocation: 1,000,163 rows, 261,831 exact duplicates, 31 points outside Brazil | Duplicates and outside points removed, then collapsed to one location per ZIP prefix (19,011 prefixes) |
| 157 customer and 7 seller ZIP prefixes have no geolocation match | Left as null coordinates |

### Warning tests (known issues, flagged but not removed)

| Test | Rows | Meaning |
|---|---|---|
| `warn_fct_orders_payment_mismatch` | 303 | Amount paid differs from items + freight by more than 1 centavo (another 273 orders are off by exactly 1 centavo, which is rounding) |
| `warn_fct_orders_status_date_conflict` | 14 | Status says delivered with no delivery date, or there's a delivery date but the status isn't delivered |
| `warn_fct_orders_no_items_active_status` | 8 | Order has no items but isn't canceled or unavailable |
| `warn_fct_orders_no_payment` | 1 | Order has no payment record |
| `warn_stg_order_payments_odd_values` | 14 | 9 payments of R$0, 2 with 0 installments, 3 with payment type `not_defined` |

## Findings

**Delivery and reviews**
- Average delivery time is 12.5 days. 6.8% of delivered orders arrive after the estimated date.
- Late orders average a review score of **2.27**, vs **4.29** for on-time orders.
![Review score share for late vs on-time orders](images/reviews_late_vs_on_time.png)

**Customers**
- 94,990 people made at least one valid purchase. Only 2,065 (2.17%) came back on a later day.
- Returning customers took a median of 74 days to come back.
- Average lifetime spend is R$321 for returning customers vs R$162 for one-time customers.
- Return visits are counted by distinct purchase day. Of the second orders, 869 of 2,888 were placed the same day as the first, so they aren't counted as a return.

**Sellers**
- 627 sellers have 30+ delivered orders. Their median late rate is 5.5%.
- For those sellers, late rate and average review score have a correlation of −0.52: the more often a seller delivers late, the lower their reviews.
![Seller late rate vs average review score](images/seller_late_rate_vs_review.png)

**Products and categories**
- The median product sold in just 1 order. Only 335 products have 30+ orders.
- Top category by revenue: `health_beauty`, about R$1.26M (items only, excluding freight).
- Lowest-rated category with a meaningful volume: `office_furniture`, 3.62 average over 1,272 orders.

## Next steps

- Move to dbt v2 (the Fusion engine) once its local version is out of preview. The project currently runs on dbt Core 1.12, which has active support until July 2027.

## Data source and license

Data: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), published by Olist on Kaggle under **CC BY-NC-SA 4.0**. The data isn't included in this repository. Download it with the steps above.