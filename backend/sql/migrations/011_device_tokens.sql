-- 011: phones registered for Android push notifications (Firebase Cloud Messaging).
-- Safe to run more than once.

CREATE TABLE IF NOT EXISTS device_tokens (
  id          INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_type   VARCHAR(10)  NOT NULL,
  user_id     INT          NOT NULL,
  token       VARCHAR(255) NOT NULL,
  platform    VARCHAR(20)  NOT NULL DEFAULT 'android',
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_seen   DATETIME     NULL,
  UNIQUE KEY ux_device_tokens_token (token),
  KEY ix_device_tokens_user (user_type, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO schema_migrations (version) VALUES ('011_device_tokens');
