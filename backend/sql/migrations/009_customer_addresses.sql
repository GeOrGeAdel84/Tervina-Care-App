-- 009: saved addresses per customer (default flag, label, details, map pin). Safe to run more than once.
-- Each customer's address from their latest order (customers.address) becomes their first, default address.

CREATE TABLE IF NOT EXISTS customer_addresses (
  id           INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  customer_id  INT          NOT NULL,
  label        VARCHAR(40)  NOT NULL DEFAULT '',
  address      TEXT         NOT NULL,
  landmark     VARCHAR(255) NOT NULL DEFAULT '',
  floor        VARCHAR(20)  NOT NULL DEFAULT '',
  apartment    VARCHAR(20)  NOT NULL DEFAULT '',
  lat          DECIMAL(10,7) NULL,
  lng          DECIMAL(10,7) NULL,
  is_default   TINYINT(1)   NOT NULL DEFAULT 0,
  created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY ix_customer_addresses_customer (customer_id),
  CONSTRAINT fk_customer_addresses_customer FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO customer_addresses (customer_id, address, landmark, lat, lng, is_default)
SELECT c.id, c.address, COALESCE(c.landmark, ''), c.lat, c.lng, 1
FROM customers c
WHERE c.address IS NOT NULL AND c.address <> ''
  AND NOT EXISTS (SELECT 1 FROM customer_addresses a WHERE a.customer_id = c.id);

INSERT IGNORE INTO schema_migrations (version) VALUES ('009_customer_addresses');
