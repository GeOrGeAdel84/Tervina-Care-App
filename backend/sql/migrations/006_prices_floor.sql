-- 006: default price per service, floor + apartment on requests, and the `services` staff permission.
-- Safe to run more than once.

SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE services ADD COLUMN default_price DECIMAL(10,2) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'services' AND column_name = 'default_price');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN floor VARCHAR(20) NOT NULL DEFAULT ''''', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'floor');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN apartment VARCHAR(20) NOT NULL DEFAULT ''''', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'apartment');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers','services'));

INSERT IGNORE INTO schema_migrations (version) VALUES ('006_prices_floor');
