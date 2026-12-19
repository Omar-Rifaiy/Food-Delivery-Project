# Food Delivery Data Warehouse and SQL Analysis

**Course:** Advanced Data Science, Practical Lab Project

## 1. Project overview

This project builds a data pipeline for a food delivery company:

1. **Extract** data from three different kinds of sources (CSV, JSON, SQLite database)
2. **Transform** it (cleaning, fixing data types, handling missing and invalid values, feature engineering)
3. **Load** it into a **Star Schema** data warehouse (SQLite) with three fact tables
4. **Analyze** the warehouse with a variety of SQL queries


## 2. Data

**Original dataset:** "Food Delivery Time Prediction" (Kaggle), `train.csv`, 45,593 orders and 20 columns.

The original file is one flat table. To simulate a company whose data lives in different systems, it was split into three sources:

| Source | File | Content | Rows |
|---|---|---|---|
| CSV | `data/sources/orders.csv` | Orders and delivery details (date, times, weather, traffic, order type, delivery location, delivery time) | 45,593 |
| JSON | `data/sources/restaurants.json` | Restaurant area type and location | 704 |
| SQLite database | `data/sources/drivers.db` | Driver age, rating, vehicle type and ve
hicle condition | 1,320 |


The three sources are joined with `Restaurant_ID` and `Delivery_person_ID`. The `City` column holds the **area type** (Urban, Metropolitian, Semi-Urban), not a city name.

`test.csv` from the original dataset has no delivery time column, so it is not used here.

## 3. Project structure

```
food_delivery_project/
├── data/
│   ├── sources/      orders.csv, restaurants.json, drivers.db
│   ├── clean/        food_delivery_clean.csv
│   └── warehouse/    food_delivery_dw.db
├── notebooks/
│   ├── 01_ingest_clean.ipynb    extract, merge, clean, build and load the star schema
│   └── 02_sql_analysis.ipynb    SQL analysis on the warehouse
├── sql/
│   └── analysis_queries.sql     the six analysis queries
└── README.md
```

## 4. How to run

**Requirements:** Python 3.11, Jupyter (or VS Code with the Python and Jupyter extensions) and these libraries:

```
pip install pandas numpy
```

**Steps:**

1. Open `notebooks/01_ingest_clean.ipynb` and choose **Run All**. It reads the three sources, cleans the data, and creates `data/warehouse/food_delivery_dw.db`. It can be re-run safely, because old tables are dropped before they are created again.
2. Open `notebooks/02_sql_analysis.ipynb` and choose **Run All**. It runs the six queries on the warehouse.
3. The same queries are available as plain SQL in `sql/analysis_queries.sql`.

## 5. Transformation steps

| Step | What was done |
|---|---|
| Merge | Left joins keep all 45,593 orders (21 columns after the merge) |
| Text | Extra spaces removed; the prefix "conditions " removed from `Weatherconditions`; the text "NaN" converted to real missing values |
| Data types | Age, ratings and multiple deliveries converted to numbers; `Time_taken(min)` (for example "(min) 24") converted to a number; dates and times converted to datetime |
| Missing values | Rows with a missing order time were dropped (1,731 rows, 3.8%). Categorical columns were filled with the mode, and age and ratings with the median |
| Duplicates | None found |
| Invalid values | Ratings and ages were checked and are valid. 156 negative restaurant latitudes (sign errors) were converted to positive. Rows with restaurant coordinates equal to 0 (missing location) were removed (3,509 rows) |
| Result | **40,353 clean orders** (from 45,593) |
| Feature engineering | `distance_km` (Haversine distance between restaurant and delivery location, 1.47 to 20.97 km) and `prep_time_min` (minutes between order time and pickup time, 5 to 15) |

## 6. Star Schema design

```
                          dim_date
                             |
   dim_drivers ------- fact_orders ------- dim_restaurants
        |                                        |
 fact_driver_daily                     fact_restaurant_daily
   (also uses dim_date)                  (also uses dim_date)
```

### Fact tables

| Fact table | Grain (one row = ...) | Keys | Measures | Rows |
|---|---|---|---|---|
| `fact_orders` | one order | ID (primary key), Delivery_person_ID, Restaurant_ID, date_id | Time_taken_min, distance_km, prep_time_min, multiple_deliveries, weather, traffic, festival, order type, delivery coordinates | 40,353 |
| `fact_driver_daily` | one driver on one day | Delivery_person_ID + date_id | orders_count, avg_time_min, total_distance_km | 25,978 |
| `fact_restaurant_daily` | one restaurant on one day | Restaurant_ID + date_id | orders_count, avg_time_min, avg_prep_min | 9,552 |

### Dimension tables

| Dimension | One row = | Key | Attributes | Rows |
|---|---|---|---|---|
| `dim_drivers` | one delivery driver | Delivery_person_ID | age, ratings, vehicle type, vehicle condition | 1,170 |
| `dim_restaurants` | one restaurant | Restaurant_ID | area type, latitude, longitude | 490 |
| `dim_date` | one calendar day | date_id (YYYYMMDD) | date, year, month, day, day name, quarter | 44 |

Primary keys and foreign keys are defined on all tables. After loading, a check confirmed that **no order is left without a matching driver, restaurant or date**.

## 7. SQL analysis

All queries are in `sql/analysis_queries.sql` and in `notebooks/02_sql_analysis.ipynb`.

| # | Question | SQL features |
|---|---|---|
| Q1 | Does the vehicle type affect delivery time? | JOIN, GROUP BY, COUNT, AVG, ORDER BY |
| Q2 | Which restaurants are the slowest? | JOIN, GROUP BY, HAVING, LIMIT |
| Q3 | Slowest 3 restaurants inside each area type | CTE (WITH), RANK() OVER (PARTITION BY) |
| Q4 | Does the distance affect delivery time? | CASE WHEN |
| Q5 | How do daily orders add up over time? | CTE, JOIN, SUM() OVER (ORDER BY) |
| Q6 | Who are the fastest drivers? | Subquery, HAVING with two conditions |

## 8. Key findings

1. **Distance clearly affects delivery time.** The average goes from 22.2 minutes for trips under 5 km, to 24.4 (5 to 10 km), and to about 30 minutes above 10 km. After 10 km the increase stops (29.8 vs 29.9), so other factors such as traffic and weather probably matter there.
2. **Vehicle type has almost no effect.** Average delivery time is between 25.7 and 26.6 minutes for all vehicle types. Bicycle has only 111 orders, so its average is less reliable.
3. **The slowest restaurants are mostly in Metropolitian areas.** 9 of the 10 slowest restaurants (with at least 50 orders) are there, the slowest averaging 28.7 minutes against about 26.3 overall.
4. **The fastest drivers use all kinds of vehicles.** The 10 fastest drivers (at least 30 orders) average 22.6 to 23.5 minutes, which agrees with finding 2.
5. **The aggregated fact tables match the detailed one.** The daily running total of orders ends at 40,353, equal to the number of rows in `fact_orders`. The data covers 44 days, from 11 February to 6 April 2022.

## 9. Decisions and limitations

- The three sources were created by splitting one public dataset, not collected from separate systems.
- Removing rows with missing restaurant coordinates reduced the restaurants from 704 to 490 in the warehouse. Their location cannot be guessed, so a distance could not be computed for them.
- Missing values were filled with the mode (categorical) and the median (numeric). If a machine learning model is added later, this filling should be done inside a pipeline after the train/test split, to avoid data leakage.
- Semi-Urban restaurants do not appear in Q3, probably because none of them reaches the minimum of 50 orders used in the query.

## 10. Possible next steps

- Add exploratory data analysis charts (distributions and correlations).
- Train a model to predict delivery time, using `distance_km`, traffic, weather and the other warehouse columns.
