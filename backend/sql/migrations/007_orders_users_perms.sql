-- 007: new staff permissions `orders` (see and work the orders board) and `users` (manage staff).
-- Existing non-super staff keep seeing orders: they are granted `orders` once. Safe to run more than once.

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers','services','orders','users'));

INSERT IGNORE INTO staff_permissions (staff_id, permission) SELECT id, 'orders' FROM staff_users WHERE is_super = 0;

INSERT IGNORE INTO schema_migrations (version) VALUES ('007_orders_users_perms');
