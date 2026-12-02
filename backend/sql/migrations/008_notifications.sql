-- 008: in-app notifications (bell + unread counter) for customers and staff. Safe to run more than once.

CREATE TABLE IF NOT EXISTS notifications (
  id           INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_type    VARCHAR(10)  NOT NULL,
  user_id      INT          NOT NULL,
  kind         VARCHAR(40)  NOT NULL,
  request_ref  VARCHAR(20)  NULL,
  title        VARCHAR(160) NOT NULL,
  body         VARCHAR(255) NOT NULL DEFAULT '',
  created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  read_at      DATETIME     NULL,
  KEY ix_notifications_user (user_type, user_id, read_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO schema_migrations (version) VALUES ('008_notifications');
