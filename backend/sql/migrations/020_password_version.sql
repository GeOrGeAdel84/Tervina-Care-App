-- 020: password version (review H1).
-- Every session token carries the password version it was issued for. Changing or resetting a password
-- bumps the column, so tokens issued before the reset stop working, including one stolen before it.
-- Idempotent per table: a half-applied run can simply be run again.

SET @has_col := (SELECT COUNT(*) FROM information_schema.columns
                 WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'pwd_ver');
SET @ddl := IF(@has_col = 0, 'ALTER TABLE customers ADD COLUMN pwd_ver INT NOT NULL DEFAULT 0', 'DO 0');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @has_col := (SELECT COUNT(*) FROM information_schema.columns
                 WHERE table_schema = DATABASE() AND table_name = 'staff_users' AND column_name = 'pwd_ver');
SET @ddl := IF(@has_col = 0, 'ALTER TABLE staff_users ADD COLUMN pwd_ver INT NOT NULL DEFAULT 0', 'DO 0');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
