-- 004_request_files: attachments on a request (the bytes live on disk in UPLOAD_DIR, only metadata is here).
-- Safe to run more than once. requests.lat / requests.lng already exist (001) and now get filled by the app.

CREATE TABLE IF NOT EXISTS request_files (
  id            INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  request_id    INT NOT NULL,
  original_name VARCHAR(160) NOT NULL,
  stored_name   VARCHAR(80) NOT NULL,
  mime          VARCHAR(60) NOT NULL,
  size          INT NOT NULL,
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_request_files_stored (stored_name),
  KEY ix_request_files_request (request_id),
  CONSTRAINT fk_request_files_request FOREIGN KEY (request_id) REFERENCES requests(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO schema_migrations (version) VALUES ('004_request_files');
