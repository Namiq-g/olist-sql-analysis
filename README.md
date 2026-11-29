# Olist E-Commerce SQL Analysis

SQL analysis of the Brazilian E-Commerce Public Dataset by Olist, written in Oracle SQL. The project answers business questions about sales, delivery performance, customers and sellers using joins, CTEs, window functions and subqueries.

## Dataset

- **Source:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
- **Size:** about 100,000 orders placed between 2016 and 2018
- **Tables used:** `customers`, `orders`, `order_items`, `products`, `category_translation`

The CSV files are not included in this repository. Download them from Kaggle and place them in a local `data/` folder.

## Tools

- Oracle Database (Free)
- Oracle SQL Developer extension for VS Code
- Git / GitHub

## Setup

1. Download the dataset from Kaggle and unzip it.
2. In the pluggable database (`FREEPDB1`), create a user:
   ```sql
   CREATE USER olist IDENTIFIED BY <password> QUOTA UNLIMITED ON USERS;
   GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW TO olist;
   ```
3. Connect as `olist` and import each CSV file with **Tables → Import Data**. Table names: `customers`, `orders`, `order_items`, `products`, `category_translation`.
4. Keep date columns as `VARCHAR2`. The queries convert them with `TO_DATE(SUBSTR(...))`.
5. Run the queries in [`sql/analysis.sql`](sql/analysis.sql).

## Queries

| # | Business question | Techniques |
|---|---|---|
| 1 | How are orders distributed by status? | `GROUP BY`, `COUNT` |
| 2 | Which states place the most orders? | `JOIN`, `GROUP BY` |
| 3 | How many unique customers are in each state? | `COUNT(DISTINCT)` |
| 4 | How does order volume change month by month? | Date conversion |
| 5 | How much revenue does each month generate? | `JOIN`, `SUM` |
| 6 | Which categories bring in the most revenue? | Multi-table `JOIN`, `LEFT JOIN`, `NVL` |
| 7 | How many orders arrive on time vs late? | `CASE WHEN` |
| 8 | What is the late delivery rate and average delivery time? | Inline view, date arithmetic |
| 9 | How does revenue change compared to the previous month? | CTE, `LAG` |
| 10 | Which are the top 3 products in each category? | Multiple CTEs, `RANK`, `PARTITION BY` |
| 11 | How does revenue accumulate over time? | `SUM() OVER` (running total) |
| 12 | How much revenue comes from each customer spending group? | `NTILE`, window function over aggregates |
| 13 | Which sellers earn more than the average seller? | Scalar subquery in `HAVING` |
| 14 | Which customers spend more than their state average? | Inline views joined on state |

## Key Findings

> Fill in after reviewing your query results. Example format:

- Revenue trend: (e.g. revenue grew through 2017 and peaked in month X)
- Top categories: (list the top 3 categories by revenue)
- Delivery: (late delivery percentage and average delivery days)
- Customers: (share of revenue from the top 25% of customers)

## Notes

- `customer_id` is generated per order, so real customers are identified with `customer_unique_id`.
- Revenue is calculated from `order_items.price` for orders with status `delivered`. Freight is excluded.
- The first and last months of the dataset contain very few orders, so growth rates there are not meaningful.

## Project Structure

```
olist-sql-analysis/
├── README.md
├── .gitignore
└── sql/
    └── analysis.sql
```
