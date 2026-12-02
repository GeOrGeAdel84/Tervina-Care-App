-- 005_map_address: the address looked up from the customer's map pin (stored once, not re-queried).
-- Safe to run more than once.

SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN map_address TEXT NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'map_address');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN map_address_source VARCHAR(20) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'map_address_source');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

INSERT IGNORE INTO schema_migrations (version) VALUES ('005_map_address');
