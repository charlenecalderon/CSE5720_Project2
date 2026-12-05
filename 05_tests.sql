-- 05_tests.sql: integrity tests
-- run after 01, 02, 03

-- part a: seed data counts
-- expected: allocation 23, delivery 20, donor 5, driver 5,
-- food_category 6, food_offer 15, partner_site 5, pickup 10
SELECT 'donor' AS table_name, COUNT(*) AS row_count FROM donor
UNION ALL SELECT 'food_category', COUNT(*) FROM food_category
UNION ALL SELECT 'partner_site',  COUNT(*) FROM partner_site
UNION ALL SELECT 'driver',        COUNT(*) FROM driver
UNION ALL SELECT 'food_offer',    COUNT(*) FROM food_offer
UNION ALL SELECT 'allocation',    COUNT(*) FROM allocation
UNION ALL SELECT 'pickup',        COUNT(*) FROM pickup
UNION ALL SELECT 'delivery',      COUNT(*) FROM delivery
ORDER BY table_name;

-- part b: integrity tests
BEGIN;

DO $tests$
DECLARE
    v_offer_id  integer;
    v_site_id   integer;
    v_food_id   integer;
    v_donor_id  integer;
    v_driver_id integer;
BEGIN
    SELECT food_id       INTO STRICT v_food_id   FROM food_category ORDER BY food_id       LIMIT 1;
    SELECT donor_id      INTO STRICT v_donor_id  FROM donor         ORDER BY donor_id      LIMIT 1;
    SELECT site_id       INTO STRICT v_site_id   FROM partner_site  ORDER BY site_id       LIMIT 1;
    SELECT food_offer_id INTO STRICT v_offer_id  FROM food_offer    ORDER BY food_offer_id LIMIT 1;
    SELECT driver_id     INTO STRICT v_driver_id FROM driver        ORDER BY driver_id     LIMIT 1;

    -- t1: offer quantity must be > 0
    -- expected: rejected
    BEGIN
        INSERT INTO food_offer (food_id, donor_id, donation_date, use_by_date, offer_quantity)
        VALUES (v_food_id, v_donor_id, CURRENT_DATE, CURRENT_DATE + 2, 0);
        RAISE EXCEPTION 'T1 FAILED: zero offer quantity was accepted';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'T1 PASSED: zero offer quantity rejected (CHECK)';
    END;

    -- t2: food offer must exist
    -- expected: rejected
    BEGIN
        INSERT INTO allocation (food_offer_id, site_id, allocate_quantity)
        VALUES (-999999, v_site_id, 1);
        RAISE EXCEPTION 'T2 FAILED: nonexistent food offer was accepted';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'T2 PASSED: nonexistent food offer rejected (FK)';
    END;

    -- t3: no duplicate offer/site claim
    -- expected: rejected
    BEGIN
        INSERT INTO allocation (food_offer_id, site_id, allocate_quantity)
        SELECT food_offer_id, site_id, 1 FROM allocation ORDER BY allocation_id LIMIT 1;
        RAISE EXCEPTION 'T3 FAILED: duplicate offer/site allocation was accepted';
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'T3 PASSED: duplicate offer/site allocation rejected (UNIQUE)';
    END;

    -- t4: invalid pickup status
    -- expected: rejected
    BEGIN
        INSERT INTO pickup (pickup_date, food_offer_id, driver_id, pickup_status)
        VALUES (CURRENT_DATE, v_offer_id, v_driver_id, 'unknown');
        RAISE EXCEPTION 'T4 FAILED: invalid pickup status was accepted';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'T4 PASSED: invalid pickup status rejected (CHECK)';
    END;

    -- t5: use by date before donation date
    -- expected: rejected
    BEGIN
        INSERT INTO food_offer (food_id, donor_id, donation_date, use_by_date, offer_quantity)
        VALUES (v_food_id, v_donor_id, CURRENT_DATE, CURRENT_DATE - 1, 10);
        RAISE EXCEPTION 'T5 FAILED: use-by date before donation date was accepted';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'T5 PASSED: use-by date before donation date rejected (CHECK)';
    END;

    -- t6: negative delivered quantity
    -- expected: rejected
    BEGIN
        INSERT INTO delivery (driver_id, allocation_id, delivered_quantity, delivery_status)
        SELECT v_driver_id, allocation_id, -1, 'delivered'
        FROM allocation ORDER BY allocation_id LIMIT 1;
        RAISE EXCEPTION 'T6 FAILED: negative delivered quantity was accepted';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'T6 PASSED: negative delivered quantity rejected (CHECK)';
    END;

    -- t7: missing site
    -- expected: rejected
    BEGIN
        INSERT INTO allocation (food_offer_id, site_id, allocate_quantity)
        VALUES (v_offer_id, NULL, 5);
        RAISE EXCEPTION 'T7 FAILED: allocation with no site was accepted';
    EXCEPTION WHEN not_null_violation THEN
        RAISE NOTICE 'T7 PASSED: missing site_id rejected (NOT NULL)';
    END;

    -- t8: text as quantity
    -- expected: rejected
    BEGIN
        INSERT INTO allocation (food_offer_id, site_id, allocate_quantity)
        VALUES (v_offer_id, v_site_id, 'ten'::integer);
        RAISE EXCEPTION 'T8 FAILED: non-numeric quantity was accepted';
    EXCEPTION WHEN invalid_text_representation THEN
        RAISE NOTICE 'T8 PASSED: non-numeric quantity rejected (invalid input)';
    END;

    -- t9: impossible date
    -- expected: rejected
    BEGIN
        INSERT INTO food_offer (food_id, donor_id, donation_date, use_by_date, offer_quantity)
        VALUES (v_food_id, v_donor_id, CURRENT_DATE, '2026-02-30'::date, 10);
        RAISE EXCEPTION 'T9 FAILED: impossible date was accepted';
    EXCEPTION WHEN datetime_field_overflow THEN
        RAISE NOTICE 'T9 PASSED: impossible date rejected (invalid input)';
    END;
END;
$tests$;

ROLLBACK;
-- expected: 9 passed, no changes saved

-- part c: no-match searches

-- c1: food that doesn't exist
-- expected: 0 rows
SELECT fo.food_offer_id, d.donor_name, fc.food_name, fo.use_by_date
FROM food_offer AS fo
JOIN donor AS d          ON fo.donor_id = d.donor_id
JOIN food_category AS fc ON fo.food_id  = fc.food_id
WHERE fo.use_by_date >= CURRENT_DATE
  AND fc.food_name ILIKE '%' || 'zucchini' || '%'
ORDER BY fo.use_by_date;

-- c2: canned goods over a year out
-- expected: 0 rows
SELECT fo.food_offer_id, fc.food_name, fc.food_type, fo.use_by_date
FROM food_offer AS fo
JOIN food_category AS fc ON fo.food_id = fc.food_id
WHERE fc.food_type = 'Canned Goods'
  AND fo.use_by_date > CURRENT_DATE + 365;

-- c3: offer id that doesn't exist
-- expected: 0 rows
SELECT * FROM allocation_summary WHERE food_offer_id = 999999;

-- part d: data audits

-- d1: over-allocated offers
-- expected: 0 rows
SELECT food_offer_id, offer_quantity, total_allocated
FROM allocation_summary
WHERE total_allocated > offer_quantity;

-- d2: deliveries bigger than allocation
-- expected: 0 rows
SELECT de.delivery_id, de.allocation_id, de.delivered_quantity, a.allocate_quantity
FROM delivery AS de
JOIN allocation AS a ON a.allocation_id = de.allocation_id
WHERE de.delivered_quantity > a.allocate_quantity;

-- part e: check nothing changed
-- expected: same counts as part a
SELECT 'food_offer' AS table_name, COUNT(*) AS row_count FROM food_offer
UNION ALL SELECT 'allocation', COUNT(*) FROM allocation
UNION ALL SELECT 'pickup',     COUNT(*) FROM pickup
UNION ALL SELECT 'delivery',   COUNT(*) FROM delivery
ORDER BY table_name;
