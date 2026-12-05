-- 019: admin sign-in hardening (review C1).
-- Adds the staff column that stops a TOTP code being replayed inside its 30 second window.
-- Idempotent: it only adds the column when it is missing, so a half-applied run can be re-run safely.

SET @has_col := (SELECT COUNT(*) FROM information_schema.columns
                 WHERE table_schema = DATABASE() AND table_name = 'staff_users' AND column_name = 'otp_last_step');
SET @ddl := IF(@has_col = 0, 'ALTER TABLE staff_users ADD COLUMN otp_last_step INT NULL', 'DO 0');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
