-- 012: records who cancelled a request, so the admin side can tell a customer cancellation
-- from a staff one. The migrate runner re-applies this if the column is missing.
ALTER TABLE requests ADD COLUMN cancelled_by VARCHAR(16) NULL;

INSERT IGNORE INTO schema_migrations (version) VALUES ('012_customer_cancel');
