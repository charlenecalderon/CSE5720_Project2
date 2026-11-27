
-- Allow safe reruns
DROP INDEX IF EXISTS idx_food_offer_use_by_date;
DROP INDEX IF EXISTS idx_allocation_site_id;
DROP INDEX IF EXISTS idx_delivery_status_allocation;

-- 1. Automatic B-Tree Indexes (PRIMARY KEY and UNIQUE)
--   PRIMARY KEY (8):
--     donor(donor_id), food_category(food_id), partner_site(site_id),
--     driver(driver_id), food_offer(food_offer_id), allocation(allocation_id),
--     pickup(pickup_id), delivery(delivery_id)
--   UNIQUE (4):
--     donor(donor_name), food_category(food_name),
--     partner_site(site_name), allocation(food_offer_id, site_id)
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

-- =============================================================
-- 2. Custom B-Tree Indexes Supporting Project Queries
-- =============================================================

--Suports q1 (search/sort) and  q4 for unclaimed unexpired offers
-- PRO: Range filtering is faster with the tradoff being that it needs extra storage and slight overhead 
-- on INSERT/UPDATE/DELETE.
CREATE INDEX idx_food_offer_use_by_date
    ON food_offer (use_by_date);

-- Supports Q2 and site level joins
-- PRO: lookups filtering or joing by site_id alone cannot use its leftmost prefix.
-- tradoff is that maintained on every allocation INSERT, UPDATE, or DELETE

CREATE INDEX idx_allocation_site_id
    ON allocation (site_id);


-- Composite B tree index that supports q2 and q3 
-- Pro: Column order puts the equality predicate first and join key second
-- tradeoff is that there is a slighty larger storage footprint when updating delivery status
CREATE INDEX idx_delivery_status_allocation
    ON delivery (delivery_status, allocation_id);

-- Refresh planner statistics after index creation
ANALYZE;

-- 3. Verify All Indexes (Auto + Custom)
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

-- 4. EXPLAIN ANALYZE Evidence

-- Plan Check A: Core read query filtered and ordered by use_by_date
EXPLAIN ANALYZE
SELECT
    fo.food_offer_id,
    d.donor_name,
    fc.food_name,
    fc.food_type,
    fo.offer_quantity,
    fo.use_by_date
FROM food_offer AS fo
JOIN donor AS d
    ON fo.donor_id = d.donor_id
JOIN food_category AS fc
    ON fo.food_id = fc.food_id
WHERE fo.use_by_date >= CURRENT_DATE
ORDER BY fo.use_by_date ASC, fo.food_offer_id ASC;

-- Plan Check B: Partner site delivery aggregate using site_id and delivery_status
EXPLAIN ANALYZE
SELECT
    ps.site_id,
    ps.site_name,
    COALESCE(SUM(de.delivered_quantity), 0) AS total_delivered_quantity
FROM partner_site AS ps
LEFT JOIN allocation AS a
    ON ps.site_id = a.site_id
LEFT JOIN delivery AS de
    ON a.allocation_id = de.allocation_id
   AND de.delivery_status = 'delivered'
GROUP BY ps.site_id, ps.site_name
ORDER BY total_delivered_quantity DESC, ps.site_id ASC;