-- Q1. Core Read Query (JOIN, WHERE, ORDER BY)
-- Backs Screen 1 (Read & Search) by listing unexpired
-- food offers with donor and category details, ordered by
-- soonest expiration date.
SELECT
    fo.food_offer_id,
    d.donor_name,
    fc.food_name,
    fc.food_type,
    fo.offer_quantity,
    fo.donation_date,
    fo.use_by_date
FROM food_offer AS fo
JOIN donor AS d
    ON fo.donor_id = d.donor_id
JOIN food_category AS fc
    ON fo.food_id = fc.food_id
WHERE fo.use_by_date >= CURRENT_DATE
ORDER BY fo.use_by_date ASC, fo.food_offer_id ASC;

-- Q2. Aggregate Report (GROUP BY + Aggregate Functions)
-- Calculates total delivered units and completed
-- delivery count per partner site 
SELECT
    ps.site_id,
    ps.site_name,
    COUNT(de.delivery_id) AS completed_deliveries,
    COALESCE(SUM(de.delivered_quantity), 0) AS total_delivered_quantity
FROM partner_site AS ps
LEFT JOIN allocation AS a
    ON ps.site_id = a.site_id
LEFT JOIN delivery AS de
    ON a.allocation_id = de.allocation_id
   AND de.delivery_status = 'delivered'
GROUP BY ps.site_id, ps.site_name
ORDER BY total_delivered_quantity DESC, ps.site_id ASC;

-- Q3. Filtered Aggregate (GROUP BY + HAVING)
-- To identify high quanitity donors over 100
SELECT
    d.donor_id,
    d.donor_name,
    COUNT(DISTINCT fo.food_offer_id) AS offers_delivered,
    SUM(de.delivered_quantity) AS total_delivered_quantity
FROM donor AS d
JOIN food_offer AS fo
    ON d.donor_id = fo.donor_id
JOIN allocation AS a
    ON fo.food_offer_id = a.food_offer_id
JOIN delivery AS de
    ON a.allocation_id = de.allocation_id
WHERE de.delivery_status = 'delivered'
GROUP BY d.donor_id, d.donor_name
HAVING SUM(de.delivered_quantity) > 100
ORDER BY total_delivered_quantity DESC;

-- Q4. Nested / Existence Query (NOT EXISTS)
-- Finds unexpired food offers with no allocations yet
-- so coordinators can assign them before they spoil.
SELECT
    fo.food_offer_id,
    d.donor_name,
    fc.food_name,
    fo.offer_quantity,
    fo.use_by_date
FROM food_offer AS fo
JOIN donor AS d
    ON fo.donor_id = d.donor_id
JOIN food_category AS fc
    ON fo.food_id = fc.food_id
WHERE fo.use_by_date >= CURRENT_DATE
  AND NOT EXISTS (
      SELECT 1
      FROM allocation AS a
      WHERE a.food_offer_id = fo.food_offer_id
  )
ORDER BY fo.use_by_date ASC;

-- Q5. CTE Query (WITH clause)
-- Finds offers whose total allocated quantity is less
-- than the offered quantity and calculates remaining units.
WITH allocation_totals AS (
    SELECT
        food_offer_id,
        SUM(allocate_quantity) AS total_allocated_quantity
    FROM allocation
    GROUP BY food_offer_id
)
SELECT
    fo.food_offer_id,
    d.donor_name,
    fc.food_name,
    fo.offer_quantity,
    COALESCE(at.total_allocated_quantity, 0) AS total_allocated_quantity,
    fo.offer_quantity - COALESCE(at.total_allocated_quantity, 0) AS remaining_quantity
FROM food_offer AS fo
JOIN donor AS d
    ON fo.donor_id = d.donor_id
JOIN food_category AS fc
    ON fo.food_id = fc.food_id
LEFT JOIN allocation_totals AS at
    ON fo.food_offer_id = at.food_offer_id
WHERE COALESCE(at.total_allocated_quantity, 0) < fo.offer_quantity
ORDER BY remaining_quantity DESC, fo.food_offer_id ASC;

-- Q6. Write Operation (INSERT representing Screen 2 API workflow)
-- Allocates part of an unclaimed offer (offer 5) to a
-- partner site and returns the newly created allocation_id.
-- Using BEGIN/ROLLBACK so this script can be rerun cleanly
-- without triggering UNIQUE(food_offer_id, site_id) on repeat runs.
BEGIN;

INSERT INTO allocation (food_offer_id, site_id, allocate_quantity)
VALUES (5, 1, 25)
RETURNING allocation_id, food_offer_id, site_id, allocate_quantity;

ROLLBACK;