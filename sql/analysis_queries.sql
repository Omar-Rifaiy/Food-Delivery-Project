-- Q1: Average delivery time per vehicle type (JOIN + GROUP BY + AVG)
SELECT d.Type_of_vehicle,
       COUNT(*) AS orders,
       ROUND(AVG(f.Time_taken_min), 1) AS avg_time_min
FROM fact_orders f
JOIN dim_drivers d ON f.Delivery_person_ID = d.Delivery_person_ID
GROUP BY d.Type_of_vehicle
ORDER BY avg_time_min;

-- Q2: Slowest 10 restaurants with at least 50 orders (HAVING + LIMIT)
SELECT r.Restaurant_ID,
       r.City AS area_type,
       COUNT(*) AS orders,
       ROUND(AVG(f.Time_taken_min), 1) AS avg_time_min
FROM fact_orders f
JOIN dim_restaurants r ON f.Restaurant_ID = r.Restaurant_ID
GROUP BY r.Restaurant_ID, r.City
HAVING COUNT(*) >= 50
ORDER BY avg_time_min DESC
LIMIT 10;

-- Q3: Slowest 3 restaurants inside each area type (CTE + RANK window function)
WITH restaurant_stats AS (
    SELECT r.Restaurant_ID,
           r.City AS area_type,
           COUNT(*) AS orders,
           ROUND(AVG(f.Time_taken_min), 1) AS avg_time_min
    FROM fact_orders f
    JOIN dim_restaurants r ON f.Restaurant_ID = r.Restaurant_ID
    GROUP BY r.Restaurant_ID, r.City
    HAVING COUNT(*) >= 50
),
ranked AS (
    SELECT *,
           RANK() OVER (PARTITION BY area_type ORDER BY avg_time_min DESC) AS rank_in_area
    FROM restaurant_stats
)
SELECT *
FROM ranked
WHERE rank_in_area <= 3
ORDER BY area_type, rank_in_area;

-- Q4: Delivery time by distance group (CASE WHEN)
SELECT CASE
         WHEN distance_km < 5  THEN '1) Short (< 5 km)'
         WHEN distance_km < 10 THEN '2) Medium (5-10 km)'
         WHEN distance_km < 15 THEN '3) Long (10-15 km)'
         ELSE '4) Very long (15+ km)'
       END AS distance_group,
       COUNT(*) AS orders,
       ROUND(AVG(Time_taken_min), 1) AS avg_time_min
FROM fact_orders
GROUP BY distance_group
ORDER BY distance_group;

-- Q5: Daily orders with running total (running total window function)
WITH daily AS (
    SELECT dt.date, dt.day_name, SUM(fr.orders_count) AS orders
    FROM fact_restaurant_daily fr
    JOIN dim_date dt ON fr.date_id = dt.date_id
    GROUP BY dt.date, dt.day_name
)
SELECT date, day_name, orders,
       SUM(orders) OVER (ORDER BY date) AS running_total
FROM daily
ORDER BY date;

-- Q6: Fastest drivers, faster than the overall average (Subquery)
SELECT d.Delivery_person_ID,
       d.Type_of_vehicle,
       SUM(fd.orders_count) AS total_orders,
       ROUND(AVG(fd.avg_time_min), 1) AS avg_time_min
FROM fact_driver_daily fd
JOIN dim_drivers d ON fd.Delivery_person_ID = d.Delivery_person_ID
GROUP BY d.Delivery_person_ID, d.Type_of_vehicle
HAVING SUM(fd.orders_count) >= 30
   AND AVG(fd.avg_time_min) < (SELECT AVG(avg_time_min) FROM fact_driver_daily)
ORDER BY avg_time_min
LIMIT 10;