-- 003_customers: customer profile saved from orders, the "customers" permission, and a stats view.

-- Safe to run more than once (each step checks first).
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN address TEXT NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'address');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN landmark VARCHAR(255) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'landmark');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN lat DECIMAL(10,7) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'lat');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN lng DECIMAL(10,7) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'lng');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers'));

-- Per customer: real orders (not cancelled/declined/deleted), completed orders, money spent
-- (completed orders minus refunds), last order. Handy for discounts by volume later.
CREATE OR REPLACE VIEW customer_stats AS
SELECT c.id AS customer_id, c.name, c.phone,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status NOT IN ('cancelled','declined') THEN 1 ELSE 0 END), 0) AS orders_count,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status = 'done' THEN 1 ELSE 0 END), 0) AS done_count,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status = 'done'
                         THEN COALESCE(r.price,0) - CASE WHEN r.refund_state = 'refunded' THEN COALESCE(r.refund_amount,0) ELSE 0 END
                         ELSE 0 END), 0) AS total_spent,
       MAX(CASE WHEN r.deleted_at IS NULL AND r.status NOT IN ('cancelled','declined') THEN r.created_at END) AS last_order_at
FROM customers c LEFT JOIN requests r ON r.customer_id = c.id
GROUP BY c.id, c.name, c.phone;

INSERT IGNORE INTO schema_migrations (version) VALUES ('003_customers');
