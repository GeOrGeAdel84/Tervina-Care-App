-- 010: forgotten passwords. A request from the app, and the "must set a new password" flag.
-- No SMS / WhatsApp / email is sent: the request shows on the dashboard and an admin issues a
-- temporary password. Safe to run more than once.

CREATE TABLE IF NOT EXISTS password_resets (
  id          INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_type   VARCHAR(10)  NOT NULL,
  user_id     INT          NOT NULL,
  phone       VARCHAR(20)  NOT NULL DEFAULT '',
  status      VARCHAR(10)  NOT NULL DEFAULT 'open',
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  handled_by  INT          NULL,
  handled_at  DATETIME     NULL,
  KEY ix_password_resets_user (user_type, user_id, status),
  KEY ix_password_resets_status (status, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN must_change_password TINYINT(1) NOT NULL DEFAULT 0', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'must_change_password');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE staff_users ADD COLUMN must_change_password TINYINT(1) NOT NULL DEFAULT 0', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'staff_users' AND column_name = 'must_change_password');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

INSERT IGNORE INTO schema_migrations (version) VALUES ('010_password_resets');
