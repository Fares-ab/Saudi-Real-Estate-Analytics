-- Saudi real estate listings (2014 - May 2022)
-- MySQL 8

USE real_estate_db;

-- category is stored as numbers, so I mapped it to names using the listing titles
CREATE OR REPLACE VIEW vw_listings_labeled AS
SELECT
    l.*,
    CASE
        WHEN category IN (2, 15) THEN 'Land'
        WHEN category IN (3, 5) THEN 'Villa'
        WHEN category IN (1, 6) THEN 'Apartment'
        WHEN category IN (7, 16) THEN 'Building'
        WHEN category IN (8, 20) THEN 'Shop'
        WHEN category IN (9, 11) THEN 'House'
        WHEN category IN (10, 13) THEN 'Rest House'
        WHEN category IN (4, 22) THEN 'Floor'
        WHEN category = 12 THEN 'Farm'
        WHEN category = 14 THEN 'Office'
        WHEN category = 17 THEN 'Warehouse'
        WHEN category = 19 THEN 'Room'
        WHEN category = 23 THEN 'Chalet'
        ELSE 'Other'
    END AS property_type
FROM real_estate_listings l;


-- quick check on the data first
SELECT
    COUNT(*) AS total_rows,
    COUNT(*) - COUNT(DISTINCT listing_id) AS duplicate_ids,
    SUM(price IS NULL OR area IS NULL) AS missing_price_or_area,
    MIN(create_date) AS first_listing,
    MAX(create_date) AS last_listing
FROM real_estate_listings;


-- sale vs rent (kept separate, mixing them makes the average price misleading)
SELECT
    listing_type,
    COUNT(*) AS listings,
    ROUND(AVG(price)) AS avg_price,
    ROUND(AVG(price_per_sqm)) AS avg_price_per_sqm,
    ROUND(AVG(area)) AS avg_area
FROM real_estate_listings
GROUP BY listing_type
ORDER BY listings DESC;


-- median price, because a few very expensive listings pull the average up
-- MySQL has no MEDIAN(), so sort the prices and take the middle one
WITH ranked AS (
    SELECT
        listing_type,
        price,
        ROW_NUMBER() OVER (PARTITION BY listing_type ORDER BY price) AS rn,
        COUNT(*) OVER (PARTITION BY listing_type) AS cnt
    FROM real_estate_listings
)
SELECT listing_type, ROUND(AVG(price)) AS median_price
FROM ranked
WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))
GROUP BY listing_type;


-- cities with the most listings
SELECT city, COUNT(*) AS listings
FROM real_estate_listings
GROUP BY city
ORDER BY listings DESC
LIMIT 10;


-- most expensive cities (sale only, skipping cities with under 100 listings)
SELECT
    city,
    COUNT(*) AS sale_listings,
    ROUND(AVG(price)) AS avg_sale_price
FROM real_estate_listings
WHERE listing_type = 'Sale'
GROUP BY city
HAVING sale_listings >= 100
ORDER BY avg_sale_price DESC
LIMIT 10;


-- property types
SELECT
    property_type,
    COUNT(*) AS listings,
    SUM(listing_type = 'Sale') AS for_sale,
    SUM(listing_type = 'Rent') AS for_rent
FROM vw_listings_labeled
GROUP BY property_type
ORDER BY listings DESC;


-- listings per year
-- 2022 stops at 16 May, so it is not a full year
SELECT
    listing_year,
    COUNT(*) AS listings,
    COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY listing_year) AS change_from_prev_year
FROM real_estate_listings
GROUP BY listing_year
ORDER BY listing_year;


-- top districts
-- grouped by city as well, some district names exist in more than one city
SELECT city, district, COUNT(*) AS listings
FROM real_estate_listings
GROUP BY city, district
ORDER BY listings DESC
LIMIT 10;


-- does price per sqm change with the size of the property?
SELECT
    CASE
        WHEN area < 250 THEN '1) Under 250'
        WHEN area < 500 THEN '2) 250 - 499'
        WHEN area < 1000 THEN '3) 500 - 999'
        WHEN area < 2000 THEN '4) 1000 - 1999'
        ELSE '5) 2000+'
    END AS area_band,
    COUNT(*) AS sale_listings,
    ROUND(AVG(price)) AS avg_sale_price,
    ROUND(AVG(price_per_sqm)) AS avg_price_per_sqm
FROM real_estate_listings
WHERE listing_type = 'Sale'
GROUP BY area_band
ORDER BY area_band;


-- villa prices per sqm across Riyadh districts (median)
-- only districts with 50+ villas, otherwise 2 or 3 listings can top the list
-- result: from 2,500 (An Nasim Al Gharbi) to 14,000 (An Nakheel), about 5.6x
WITH ranked AS (
    SELECT
        district,
        price_per_sqm,
        ROW_NUMBER() OVER (PARTITION BY district ORDER BY price_per_sqm) AS rn,
        COUNT(*) OVER (PARTITION BY district) AS cnt
    FROM vw_listings_labeled
    WHERE city = 'الرياض'
      AND listing_type = 'Sale'
      AND property_type = 'Villa'
)
SELECT
    district,
    MAX(cnt) AS villa_listings,
    ROUND(AVG(price_per_sqm)) AS median_price_per_sqm
FROM ranked
WHERE cnt >= 50
  AND rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))
GROUP BY district
ORDER BY median_price_per_sqm DESC;
