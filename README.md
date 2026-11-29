# Olist Marketplace Pipeline

An analytics engineering project built with Python, DuckDB and dbt Core on the public Olist Brazilian e-commerce dataset (about 100,000 orders, 2016–2018).

The raw CSV files load into DuckDB as text. dbt then cleans, tests and models them into tables for orders, customers, sellers, products and category performance. Data problems found along the way are fixed in the models or flagged by warning tests, and both are listed below.

All money values are in **Brazilian reais (R$)**.

## Pipeline

```mermaid
flowchart LR
    csv[("9 Olist CSV files<br/>Kaggle")] --> load["scripts/load_raw.py"] --> raw[("DuckDB<br/>raw schema")]

    subgraph seeds["Seeds"]
        seed_corr["category_translation_corrections"]
        seed_supp["category_translation_supplement"]
    end

    subgraph staging["Staging (views)"]
        stg_orders
        stg_order_items
        stg_order_payments
        stg_order_reviews
        stg_customers
        stg_sellers
        stg_products
        stg_product_categories
        stg_geolocation
    end

    subgraph intermediate["Intermediate"]
        int_order_reviews_latest
        int_zip_prefix_locations
    end

    subgraph marts["Marts (tables)"]
        fct_orders
        dim_customers
        dim_sellers
        dim_products
        mart_category_performance
    end

    raw --> staging
    seed_corr --> stg_product_categories
    seed_supp --> stg_product_categories

    stg_order_reviews --> int_order_reviews_latest
    stg_geolocation --> int_zip_prefix_locations

    stg_orders --> fct_orders
    stg_customers --> fct_orders
    stg_order_items --> fct_orders
    stg_order_payments --> fct_orders
    int_order_reviews_latest --> fct_orders

    fct_orders --> dim_customers
    stg_customers --> dim_customers

    fct_orders --> dim_sellers
    stg_sellers --> dim_sellers
    stg_order_items --> dim_sellers
    int_zip_prefix_locations --> dim_sellers

    fct_orders --> dim_products
    stg_products --> dim_products
    stg_product_categories --> dim_products
    stg_order_items --> dim_products

    dim_products --> mart_category_performance
    fct_orders --> mart_category_performance
    stg_order_items --> mart_category_performance

    classDef src  fill:#e8eef7,stroke:#5b7bb2,color:#1f2328
    classDef seed fill:#f5eedf,stroke:#b08a4a,color:#1f2328
    classDef stg  fill:#ecf3ec,stroke:#6b8f6b,color:#1f2328
    classDef int  fill:#f1ecf5,stroke:#8a6fa8,color:#1f2328
    classDef mart fill:#fbeee3,stroke:#c07a3a,color:#1f2328

    class csv,load,raw src
    class seed_corr,seed_supp seed
    class stg_orders,stg_order_items,stg_order_payments,stg_order_reviews,stg_customers,stg_sellers,stg_products,stg_product_categories,stg_geolocation stg
    class int_order_reviews_latest,int_zip_prefix_locations int
    class fct_orders,dim_customers,dim_sellers,dim_products,mart_category_performance mart
```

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
```

The build ends with 5 warnings. Those are the data-quality warning tests described below, and they're expected.

To browse the tables: `duckdb -ui olist.duckdb` opens a browser UI at `localhost:4213`. Close it before running dbt again, because DuckDB allows only one writer at a time.

## Project structure

```
scripts/load_raw.py        loads data/raw/*.csv into DuckDB as raw text tables
seeds/                     small hand-made CSVs (category translation fixes)
models/staging/            one model per source table: rename, cast types, clean text
models/intermediate/       reusable steps: latest review per order, one location per ZIP prefix
models/marts/              final tables for analysis
tests/                     custom tests (assert_ = must pass, warn_ = known data issues)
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

**Customers**
- 94,990 people made at least one valid purchase. Only 2,065 (2.17%) came back on a later day.
- Returning customers took a median of 74 days to come back.
- Average lifetime spend is R$321 for returning customers vs R$162 for one-time customers.
- Return visits are counted by distinct purchase day. Of the second orders, 869 of 2,888 were placed the same day as the first, so they aren't counted as a return.

**Sellers**
- 627 sellers have 30+ delivered orders. Their median late rate is 5.5%.
- For those sellers, late rate and average review score have a correlation of −0.52: the more often a seller delivers late, the lower their reviews.

**Products and categories**
- The median product sold in just 1 order. Only 335 products have 30+ orders.
- Top category by revenue: `health_beauty`, about R$1.26M (items only, excluding freight).
- Lowest-rated category with a meaningful volume: `office_furniture`, 3.62 average over 1,272 orders.

## Data source and license

Data: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), published by Olist on Kaggle under **CC BY-NC-SA 4.0**. The data isn't included in this repository. Download it with the steps above.