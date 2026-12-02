-- 001_init: core schema for Tervina Care (MySQL 8, utf8mb4).

CREATE TABLE IF NOT EXISTS schema_migrations (
  version     VARCHAR(100) NOT NULL PRIMARY KEY,
  applied_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE customers (
  id             INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  phone          VARCHAR(20)  NOT NULL,
  name           VARCHAR(160) NOT NULL DEFAULT '',
  password_hash  VARCHAR(255) NOT NULL,
  active         TINYINT(1)   NOT NULL DEFAULT 1,
  failed_logins  INT          NOT NULL DEFAULT 0,
  locked_until   DATETIME NULL,
  created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_login_at  DATETIME NULL,
  UNIQUE KEY uq_customers_phone (phone)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE staff_users (
  id             INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  username       VARCHAR(60)  NOT NULL,
  name           VARCHAR(160) NOT NULL DEFAULT '',
  password_hash  VARCHAR(255) NOT NULL,
  is_super       TINYINT(1)   NOT NULL DEFAULT 0,
  female         TINYINT(1)   NOT NULL DEFAULT 0,
  active         TINYINT(1)   NOT NULL DEFAULT 1,
  otp_secret     VARCHAR(64) NULL,
  failed_logins  INT          NOT NULL DEFAULT 0,
  locked_until   DATETIME NULL,
  created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_login_at  DATETIME NULL,
  UNIQUE KEY uq_staff_username (username)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Per-user permissions: change_status, cancel, returns, delete. Super admins have all of them.
CREATE TABLE staff_permissions (
  staff_id    INT NOT NULL,
  permission  VARCHAR(40) NOT NULL,
  PRIMARY KEY (staff_id, permission),
  CONSTRAINT fk_perm_staff FOREIGN KEY (staff_id) REFERENCES staff_users(id) ON DELETE CASCADE,
  CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE otp_challenges (
  id          VARCHAR(64) NOT NULL PRIMARY KEY,
  staff_id    INT NOT NULL,
  code_hash   VARCHAR(255) NULL,
  expires_at  DATETIME NOT NULL,
  attempts    INT NOT NULL DEFAULT 0,
  used        TINYINT(1) NOT NULL DEFAULT 0,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY ix_otp_staff (staff_id),
  CONSTRAINT fk_otp_staff FOREIGN KEY (staff_id) REFERENCES staff_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE categories (
  id          INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code        VARCHAR(40)  NOT NULL,
  name_ar     VARCHAR(160) NOT NULL,
  name_en     VARCHAR(160) NOT NULL,
  desc_ar     TEXT NOT NULL,
  desc_en     TEXT NOT NULL,
  icon        VARCHAR(60)  NOT NULL DEFAULT 'medical_services',
  image       VARCHAR(255) NOT NULL DEFAULT '',
  sort_order  INT NOT NULL DEFAULT 0,
  active      TINYINT(1) NOT NULL DEFAULT 1,
  UNIQUE KEY uq_categories_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE services (
  id           INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code         VARCHAR(40)  NOT NULL,
  category_id  INT NOT NULL,
  name_ar      VARCHAR(200) NOT NULL,
  name_en      VARCHAR(200) NOT NULL,
  desc_ar      TEXT NOT NULL,
  desc_en      TEXT NOT NULL,
  image        VARCHAR(255) NOT NULL DEFAULT '',
  sort_order   INT NOT NULL DEFAULT 0,
  active       TINYINT(1) NOT NULL DEFAULT 1,
  UNIQUE KEY uq_services_code (code),
  KEY ix_services_category (category_id),
  CONSTRAINT fk_services_category FOREIGN KEY (category_id) REFERENCES categories(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- status: new -> quoted -> confirmed -> on_way -> done ; side exits: declined (customer), cancelled (staff)
CREATE TABLE requests (
  id              INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  ref             VARCHAR(20) NULL,
  customer_id     INT NOT NULL,
  service_id      INT NOT NULL,
  patient_name    VARCHAR(160) NOT NULL,
  phone           VARCHAR(20)  NOT NULL,
  address         TEXT NOT NULL,
  landmark        VARCHAR(255) NOT NULL DEFAULT '',
  lat             DECIMAL(10,7) NULL,
  lng             DECIMAL(10,7) NULL,
  symptoms        TEXT NOT NULL,
  notes           TEXT NOT NULL,
  preferred_time  VARCHAR(120) NOT NULL DEFAULT '',
  status          VARCHAR(20) NOT NULL DEFAULT 'new',
  price           DECIMAL(10,2) NULL,
  visit_time      VARCHAR(120) NULL,
  paid_online     TINYINT(1) NOT NULL DEFAULT 0,
  cancel_reason   VARCHAR(255) NULL,
  refund_state    VARCHAR(20) NOT NULL DEFAULT 'none',
  refund_amount   DECIMAL(10,2) NULL,
  refund_reason   VARCHAR(255) NULL,
  deleted_at      DATETIME NULL,
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_requests_ref (ref),
  KEY ix_requests_customer (customer_id),
  KEY ix_requests_service (service_id),
  KEY ix_requests_status (status),
  CONSTRAINT fk_requests_customer FOREIGN KEY (customer_id) REFERENCES customers(id),
  CONSTRAINT fk_requests_service FOREIGN KEY (service_id) REFERENCES services(id),
  CONSTRAINT ck_requests_status CHECK (status IN ('new','quoted','confirmed','on_way','done','declined','cancelled')),
  CONSTRAINT ck_requests_refund CHECK (refund_state IN ('none','requested','refunded'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every price offer. The latest one with state 'offered' is the live quote.
CREATE TABLE quotes (
  id          INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  request_id  INT NOT NULL,
  price       DECIMAL(10,2) NOT NULL,
  visit_time  VARCHAR(120) NOT NULL DEFAULT '',
  note        VARCHAR(255) NOT NULL DEFAULT '',
  state       VARCHAR(20) NOT NULL DEFAULT 'offered',
  created_by  INT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY ix_quotes_request (request_id),
  CONSTRAINT fk_quotes_request FOREIGN KEY (request_id) REFERENCES requests(id) ON DELETE CASCADE,
  CONSTRAINT fk_quotes_staff FOREIGN KEY (created_by) REFERENCES staff_users(id) ON DELETE SET NULL,
  CONSTRAINT ck_quotes_state CHECK (state IN ('offered','accepted','declined','superseded'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Audit trail: who did what to a request, and when.
CREATE TABLE request_events (
  id          INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  request_id  INT NOT NULL,
  actor_type  VARCHAR(20) NOT NULL,
  actor_id    INT NULL,
  action      VARCHAR(40) NOT NULL,
  details     JSON NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY ix_events_request (request_id),
  CONSTRAINT fk_events_request FOREIGN KEY (request_id) REFERENCES requests(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO schema_migrations (version) VALUES ('001_init');
