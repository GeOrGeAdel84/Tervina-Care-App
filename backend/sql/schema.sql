-- Tervina Care: full MySQL 8 schema + seed catalog. GENERATED from sql/migrations/*.sql
-- (python scripts/build_schema.py). Run once on an empty database:
--   CREATE DATABASE tervina CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
--   USE tervina;  then run this file.
-- It contains no passwords. The first super admin is created by `python -m app.seed`.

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
  pwd_ver        INT          NOT NULL DEFAULT 0,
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
  pwd_ver        INT          NOT NULL DEFAULT 0,
  is_super       TINYINT(1)   NOT NULL DEFAULT 0,
  female         TINYINT(1)   NOT NULL DEFAULT 0,
  active         TINYINT(1)   NOT NULL DEFAULT 1,
  otp_secret     VARCHAR(64) NULL,
  otp_last_step  INT NULL,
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


-- 002_seed_catalog: the nine service categories and 27 services from the app.
-- Safe to re-run: existing codes are left alone.

INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('gp','طبيب ممارس عام','General practitioner','كشف منزلي بطبيب ممارس عام','Home visit by a general practitioner','medical_information','assets/images/ai/cat_gp.jpg',0);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('specialists','طبيب أخصائي أو استشاري','Specialist or consultant','كشف منزلي بطبيب أخصائي أو استشاري','Home visit by a specialist or consultant','local_hospital','assets/images/ai/cat_specialists.jpg',1);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('nursing','تمريض منزلي خاص','Private home nursing','تمريض محترف في البيت، زيارة أو إقامة','Professional nursing at home, visits or stays','medical_services','assets/images/ai/cat_nursing.jpg',2);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('elderly','رعاية المرضى وكبار السن','Patient and elderly care','خدمات الرعاية التمريضية للمرضى وكبار السن','Nursing care for patients and seniors','elderly','assets/images/ai/cat_elderly.jpg',3);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('radiology','الأشعة','Radiology','X-ray، سونار، إيكو، دوبلر','X-ray, ultrasound, echo, Doppler','radar','assets/images/ai/cat_radiology.jpg',4);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('homeexams','الفحوصات المنزلية','Home examinations','رسم قلب في المنزل','ECG at home','home_work','assets/images/ai/cat_homeexams.jpg',5);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('lab','المعمل والتحاليل','Lab and tests','سحب تحاليل وعينات من المنزل','Lab tests and samples collected at home','science','assets/images/ai/cat_lab.jpg',6);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('physio','العلاج الطبيعي','Physiotherapy','جلسات علاج طبيعي وتأهيل حركي','Physiotherapy and mobility rehabilitation sessions','accessibility_new','assets/images/ai/cat_physio.jpg',7);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order) VALUES ('equipment','الأجهزة الطبية','Medical equipment','شراء أو تأجير الأجهزة الطبية','Buy or rent medical equipment','monitor_heart','assets/images/ai/cat_equipment.jpg',8);

INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'n1',id,'الحقن والمحاليل','Injections and IV fluids','تركيب كانيولا، محلول وريدي، حقن عضلي ووريدي، اختبار حساسية','Cannula placement, IV fluids, intramuscular and intravenous injections, allergy tests','assets/images/ai/n1.jpg',1 FROM categories WHERE code='nursing';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'n2',id,'الجروح والغرز','Wounds and stitches','غيار، فك غرز، غيارات القدم السكري، تنظيف بجهاز الفاكيوم','Dressings, stitch removal, diabetic foot dressings, vacuum-device cleaning','assets/images/ai/n2.jpg',2 FROM categories WHERE code='nursing';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'n3',id,'تمريض الأطفال','Pediatric nursing','تشفيط البلغم، تنظيف الأنف','Phlegm suction, nasal cleaning','assets/images/ai/n3.jpg',3 FROM categories WHERE code='nursing';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'n4',id,'تركيب القسطرة البولية','Urinary catheter placement','تحت إشراف طبيب متخصص','Under the supervision of a specialist doctor','assets/images/ai/n4.jpg',4 FROM categories WHERE code='nursing';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'n5',id,'خدمات تمريضية أخرى','Other nursing services','تشفيط، تغيير أنبوبة التغذية، جلسة نيبوليزر، جلسة أكسجين، مساج ليمفاوي','Suction, feeding tube change, nebulizer session, oxygen session, lymphatic massage','assets/images/ai/n5.jpg',5 FROM categories WHERE code='nursing';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'g1',id,'كشف منزلي','Home visit','طلب كشف منزلي بطبيب ممارس عام','Request a home visit by a general practitioner','assets/images/ai/g1.jpg',1 FROM categories WHERE code='gp';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'el1',id,'الرعاية التمريضية للمرضى وكبار السن','Nursing care for patients and seniors','رعاية تمريضية للمرضى وكبار السن في البيت','Nursing care for patients and seniors at home','assets/images/ai/el1.jpg',1 FROM categories WHERE code='elderly';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'l1',id,'سحب تحاليل وعينات من المنزل','Home lab sampling','سحب التحاليل والعينات من المنزل','Lab tests and samples collected at home','assets/images/ai/l1.jpg',1 FROM categories WHERE code='lab';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'p1',id,'جلسات علاج طبيعي وتأهيل حركي','Physiotherapy and rehab sessions','جلسات علاج طبيعي وتأهيل حركي في البيت','Physiotherapy and mobility rehab sessions at home','assets/images/ai/p1.jpg',1 FROM categories WHERE code='physio';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's1',id,'باطنة عامة','General internal medicine','طلب كشف منزلي','Request a home visit','assets/images/ai/s1.jpg',1 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's2',id,'جراحة عامة','General surgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s2.jpg',2 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's3',id,'نساء وتوليد','Obstetrics and gynecology','طلب كشف منزلي','Request a home visit','assets/images/ai/s3.jpg',3 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's4',id,'أطفال','Pediatrics','طلب كشف منزلي','Request a home visit','assets/images/ai/s4.jpg',4 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's5',id,'عظام','Orthopedics','طلب كشف منزلي','Request a home visit','assets/images/ai/s5.jpg',5 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's6',id,'القلب والأوعية الدموية','Cardiology','طلب كشف منزلي','Request a home visit','assets/images/ai/s6.jpg',6 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's7',id,'صدر','Chest','طلب كشف منزلي','Request a home visit','assets/images/ai/s7.jpg',7 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's8',id,'جراحة مخ وأعصاب','Neurosurgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s8.jpg',8 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's9',id,'جراحة المسالك البولية','Urology surgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s9.jpg',9 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's10',id,'جلدية','Dermatology','طلب كشف منزلي','Request a home visit','assets/images/ai/s10.jpg',10 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 's11',id,'أنف وأذن وحنجرة','Ear, nose and throat','طلب كشف منزلي','Request a home visit','assets/images/ai/s11.jpg',11 FROM categories WHERE code='specialists';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'r1',id,'X-ray','X-ray','طلب الخدمة في المنزل','Request this service at home','assets/images/ai/r1.jpg',1 FROM categories WHERE code='radiology';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'r2',id,'سونار','Ultrasound','طلب الخدمة في المنزل','Request this service at home','assets/images/ai/r2.jpg',2 FROM categories WHERE code='radiology';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'r3',id,'دوبلر','Doppler','طلب الخدمة في المنزل','Request this service at home','assets/images/ai/r3.jpg',3 FROM categories WHERE code='radiology';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'r4',id,'إيكو','Echo','طلب الخدمة في المنزل','Request this service at home','assets/images/ai/r4.jpg',4 FROM categories WHERE code='radiology';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'x2',id,'رسم قلب منزلي','Home ECG','طلب الفحص في المنزل','Request this exam at home','assets/images/ai/x2.jpg',1 FROM categories WHERE code='homeexams';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'q1',id,'شراء','Buy','الأصناف والأسعار تُضاف قريبًا','Items and prices coming soon','assets/images/ai/q1.jpg',1 FROM categories WHERE code='equipment';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'q2',id,'تأجير','Rent','الأصناف والأسعار تُضاف قريبًا','Items and prices coming soon','assets/images/ai/q2.jpg',2 FROM categories WHERE code='equipment';

INSERT IGNORE INTO schema_migrations (version) VALUES ('002_seed_catalog');


-- 003_customers: customer profile saved from orders, the "customers" permission, and a stats view.

-- Safe to run more than once (each step checks first).
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN address TEXT NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'address');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN landmark VARCHAR(255) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'landmark');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN lat DECIMAL(10,7) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'lat');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE customers ADD COLUMN lng DECIMAL(10,7) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'customers' AND column_name = 'lng');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers'));

-- Per customer: real orders (not cancelled/declined/deleted), completed orders, money spent
-- (completed orders minus refunds), last order. Handy for discounts by volume later.
CREATE OR REPLACE VIEW customer_stats AS
SELECT c.id AS customer_id, c.name, c.phone,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status NOT IN ('cancelled','declined') THEN 1 ELSE 0 END), 0) AS orders_count,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status = 'done' THEN 1 ELSE 0 END), 0) AS done_count,
       COALESCE(SUM(CASE WHEN r.deleted_at IS NULL AND r.status = 'done'
                         THEN COALESCE(r.price,0) - CASE WHEN r.refund_state = 'refunded' THEN COALESCE(r.refund_amount,0) ELSE 0 END
                         ELSE 0 END), 0) AS total_spent,
       MAX(CASE WHEN r.deleted_at IS NULL AND r.status NOT IN ('cancelled','declined') THEN r.created_at END) AS last_order_at
FROM customers c LEFT JOIN requests r ON r.customer_id = c.id
GROUP BY c.id, c.name, c.phone;

INSERT IGNORE INTO schema_migrations (version) VALUES ('003_customers');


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


-- 006: default price per service, floor + apartment on requests, and the `services` staff permission.
-- Safe to run more than once.

SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE services ADD COLUMN default_price DECIMAL(10,2) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'services' AND column_name = 'default_price');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN floor VARCHAR(20) NOT NULL DEFAULT ''''', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'floor');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN apartment VARCHAR(20) NOT NULL DEFAULT ''''', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'apartment');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers','services'));

INSERT IGNORE INTO schema_migrations (version) VALUES ('006_prices_floor');


-- 007: new staff permissions `orders` (see and work the orders board) and `users` (manage staff).
-- Existing non-super staff keep seeing orders: they are granted `orders` once. Safe to run more than once.

SET @s := (SELECT IF(COUNT(*) > 0, 'ALTER TABLE staff_permissions DROP CHECK ck_perm_name', 'SELECT 1') FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'staff_permissions' AND constraint_name = 'ck_perm_name');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;
ALTER TABLE staff_permissions
  ADD CONSTRAINT ck_perm_name CHECK (permission IN ('change_status','cancel','returns','delete','customers','services','orders','users'));

INSERT IGNORE INTO staff_permissions (staff_id, permission) SELECT id, 'orders' FROM staff_users WHERE is_super = 0;

INSERT IGNORE INTO schema_migrations (version) VALUES ('007_orders_users_perms');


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


-- 012: records who cancelled a request, so the admin side can tell a customer cancellation
-- from a staff one. The migrate runner re-applies this if the column is missing.
ALTER TABLE requests ADD COLUMN cancelled_by VARCHAR(16) NULL;

INSERT IGNORE INTO schema_migrations (version) VALUES ('012_customer_cancel');


-- 013: "زيارة طبيب" replaces the doctor cards. One top-level category with two sub-categories
-- (أخصائي, استشاري). Each sub-category has its own services (own prices); names carry the profession
-- prefix. The GP category and the old "specialists" category are hidden (rows kept, so old orders still open).
-- Idempotent: safe to re-run.
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE categories ADD COLUMN parent_code VARCHAR(40) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'categories' AND column_name = 'parent_code');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('visit','زيارة طبيب','Doctor visit','كشف منزلي بطبيب أخصائي أو استشاري','Home visit by a specialist or consultant','medical_information','assets/images/ai/cat_gp.jpg',0,NULL);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('visit_specialist','أخصائي','Specialist','اختار التخصص','Pick a specialty','local_hospital','assets/images/ai/s1.jpg',0,'visit');
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('visit_consultant','استشاري','Consultant','اختار التخصص','Pick a specialty','local_hospital','assets/images/ai/s6.jpg',1,'visit');

UPDATE categories SET active = 0 WHERE code IN ('gp','specialists');

-- the 11 existing specialties become the specialist list (same service rows, so orders and prices stay)
UPDATE services SET category_id = (SELECT id FROM categories WHERE code='visit_specialist') WHERE code IN ('s1','s2','s3','s4','s5','s6','s7','s8','s9','s10','s11');
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's1' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's2' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's3' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's4' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's5' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's6' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's7' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's8' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's9' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's10' AND name_ar NOT LIKE 'أخصائي%';
UPDATE services SET name_ar = CONCAT('أخصائي ', name_ar), name_en = CONCAT('Specialist ', name_en) WHERE code = 's11' AND name_ar NOT LIKE 'أخصائي%';

INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs1',id,'استشاري باطنة عامة','Consultant General internal medicine','طلب كشف منزلي','Request a home visit','assets/images/ai/s1.jpg',1 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs2',id,'استشاري جراحة عامة','Consultant General surgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s2.jpg',2 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs3',id,'استشاري نساء وتوليد','Consultant Obstetrics and gynecology','طلب كشف منزلي','Request a home visit','assets/images/ai/s3.jpg',3 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs4',id,'استشاري أطفال','Consultant Pediatrics','طلب كشف منزلي','Request a home visit','assets/images/ai/s4.jpg',4 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs5',id,'استشاري عظام','Consultant Orthopedics','طلب كشف منزلي','Request a home visit','assets/images/ai/s5.jpg',5 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs6',id,'استشاري القلب والأوعية الدموية','Consultant Cardiology','طلب كشف منزلي','Request a home visit','assets/images/ai/s6.jpg',6 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs7',id,'استشاري صدر','Consultant Chest','طلب كشف منزلي','Request a home visit','assets/images/ai/s7.jpg',7 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs8',id,'استشاري جراحة مخ وأعصاب','Consultant Neurosurgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s8.jpg',8 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs9',id,'استشاري جراحة المسالك البولية','Consultant Urology surgery','طلب كشف منزلي','Request a home visit','assets/images/ai/s9.jpg',9 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs11',id,'استشاري أنف وأذن وحنجرة','Consultant Ear, nose and throat','طلب كشف منزلي','Request a home visit','assets/images/ai/s11.jpg',11 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c1',id,'استشاري جراحة القلب والصدر','Consultant Cardiothoracic surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',12 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c2',id,'استشاري جراحة الأوعية الدموية','Consultant Vascular surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',13 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c3',id,'استشاري الأورام','Consultant Oncology','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',14 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c4',id,'استشاري جراحة التجميل والحروق','Consultant Plastic and burns surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',15 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c5',id,'استشاري أمراض الدم','Consultant Hematology','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',16 FROM categories WHERE code='visit_consultant';

-- dermatology is not offered: hidden (not deleted) so any old order that points to it still opens
UPDATE services SET active = 0 WHERE code IN ('s10','cs10');

INSERT IGNORE INTO schema_migrations (version) VALUES ('013_doctor_visit');


-- 014: "فريق رعاية طبية" replaces the nursing card and the patient/elderly care card. One group with four types
-- (مرافق أو جليس، مساعد تمريض، تمريض، تمريض رعاية مركزة). The five existing nursing services stay under تمريض.
-- Orders for these services carry the caregiver gender (ذكر أو أنثى) in requests.caregiver_gender.
-- Old rows are hidden, not deleted, so old orders open. Idempotent.
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN caregiver_gender VARCHAR(10) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'caregiver_gender');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('careteam','فريق رعاية طبية','Medical care team','مرافق، مساعد تمريض، تمريض، أو تمريض رعاية مركزة في البيت','Companion, nursing assistant, nurse or intensive-care nurse at home','medical_services','assets/images/ai/cat_nursing.jpg',2,NULL);
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('care_companion','مرافق أو جليس','Companion or sitter','مرافقة ومتابعة ومساعدة يومية، من غير إجراءات تمريضية','Company, follow-up and daily help, no nursing procedures','elderly','assets/images/ai/el1.jpg',0,'careteam');
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('care_assistant','مساعد تمريض','Nursing assistant','رعاية شخصية ومتابعة العلامات الحيوية وإعطاء الدواء بالفم','Personal care, vital signs and oral medication','medical_services','assets/images/ai/cat_elderly.jpg',1,'careteam');
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('care_nurse','تمريض','Nursing','الحقن والمحاليل، الجروح والغرز، تمريض الأطفال، القسطرة وغيرها','Injections, IV, wounds, pediatric nursing, catheters and more','medical_services','assets/images/ai/cat_nursing.jpg',2,'careteam');
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('care_icu','تمريض رعاية مركزة','Intensive-care nursing','رعاية الحالات الحرجة والمتصلين بأجهزة في البيت','Care for critical patients and those on devices at home','monitor_heart','assets/images/ai/n5.jpg',3,'careteam');

UPDATE categories SET active = 0 WHERE code IN ('nursing','elderly');
UPDATE categories SET sort_order = 1 WHERE code = 'radiology';

UPDATE services SET category_id = (SELECT id FROM categories WHERE code='care_nurse') WHERE code IN ('n1','n2','n3','n4','n5');

INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cc1',id,'مرافق أو جليس','Companion or sitter','يرافق المريض أو كبير السن ويفضل جنبه:
• الجلوس والمؤانسة ومتابعة حالته
• مساعدته في الأكل والشرب والحركة داخل البيت
• تذكيره بمواعيد الدواء
• مرافقته للمستشفى أو العيادة أو الفحوصات
• لا يقوم بإجراءات تمريضية','Keeps the patient or senior company: sitting and follow-up, help with eating, drinking and moving around, medicine reminders, going with them to hospital or clinic. No nursing procedures.','assets/images/ai/el1.jpg',1 FROM categories WHERE code='care_companion';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ca1',id,'مساعد تمريض','Nursing assistant','رعاية شخصية ومتابعة بسيطة تحت إشراف الطبيب:
• المساعدة في الاستحمام والنظافة الشخصية وتغيير الملابس
• تغيير وضع المريض للوقاية من قرح الفراش
• قياس الضغط والنبض والحرارة والسكر وتسجيلها
• إعطاء الأدوية بالفم حسب الجدول
• مساعدة التمريض في الرعاية اليومية','Personal care and simple follow-up under the doctor: bathing and hygiene, repositioning to prevent bed sores, blood pressure, pulse, temperature and sugar readings, oral medicine on schedule.','assets/images/ai/cat_elderly.jpg',1 FROM categories WHERE code='care_assistant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ci1',id,'تمريض رعاية مركزة','Intensive-care nursing','رعاية الحالات الحرجة في البيت:
• متابعة جهاز التنفس والأكسجين وتغيير الأجهزة
• الشفط والتغذية بالأنبوبة والقسطرة
• مراقبة مستمرة للعلامات الحيوية والمحاليل والحقن الوريدية
• التعامل مع الطوارئ بالتنسيق مع الطبيب المعالج
• رعاية ما بعد العمليات والمرضى المتصلين بأجهزة','Care for critical patients at home: ventilator and oxygen follow-up, suction, tube feeding and catheters, continuous monitoring of vitals and IV therapy, emergencies with the treating doctor.','assets/images/ai/n5.jpg',1 FROM categories WHERE code='care_icu';

INSERT IGNORE INTO schema_migrations (version) VALUES ('014_care_team');


-- 015: "دار مسنين تيرفينا" (care home): four room types as services. Shared rooms (ch2, ch3, ch4) carry the patient's gender in requests.patient_gender.
-- Home card order: visit, careteam, carehome, radiology, homeexams, lab, physio, equipment. Idempotent.
SET @s := (SELECT IF(COUNT(*) = 0, 'ALTER TABLE requests ADD COLUMN patient_gender VARCHAR(10) NULL', 'SELECT 1') FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'requests' AND column_name = 'patient_gender');
PREPARE st FROM @s;
EXECUTE st;
DEALLOCATE PREPARE st;

INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES ('carehome','دار مسنين تيرفينا','Tervina Care Home','إقامة كاملة برعاية طبية وتمريضية على مدار الساعة','Full stay with round-the-clock medical and nursing care','elderly','assets/images/ai/cat_carehome.jpg',2,NULL);

INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ch1',id,'غرفة فردي VIP','VIP single room','غرفة خاصة لشخص واحد:
• تلفزيون وتحكم في الإضاءة
• راحة وخصوصية كاملة','A private room for one person: TV, own light control, full comfort and privacy.','assets/images/ai/ch1.jpg',1 FROM categories WHERE code='carehome';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ch2',id,'سرير في غرفة زوجي','Bed in a double room','شخصين في الغرفة، ولازم يكونوا نفس النوع (رجال مع رجال، سيدات مع سيدات)','Two people in the room, same gender (men with men, women with women).','assets/images/ai/ch2.jpg',2 FROM categories WHERE code='carehome';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ch3',id,'سرير في غرفة ثلاثي','Bed in a triple room','سرير في غرفة من ٣ أسرّة، لنفس النوع','One bed in a 3-bed room, same gender.','assets/images/ai/ch3.jpg',3 FROM categories WHERE code='carehome';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'ch4',id,'سرير في غرفة رباعي','Bed in a quad room','سرير في غرفة من ٤ أسرّة، لنفس النوع','One bed in a 4-bed room, same gender.','assets/images/ai/ch4.jpg',4 FROM categories WHERE code='carehome';

UPDATE categories SET sort_order = 0 WHERE code = 'visit';
UPDATE categories SET sort_order = 1 WHERE code = 'careteam';
UPDATE categories SET sort_order = 2 WHERE code = 'carehome';
UPDATE categories SET sort_order = 3 WHERE code = 'radiology';
UPDATE categories SET sort_order = 4 WHERE code = 'homeexams';
UPDATE categories SET sort_order = 5 WHERE code = 'lab';
UPDATE categories SET sort_order = 6 WHERE code = 'physio';
UPDATE categories SET sort_order = 7 WHERE code = 'equipment';

INSERT IGNORE INTO schema_migrations (version) VALUES ('015_care_home');


-- 016: the double room (ch2) has its own bathroom; say so in the room description.
UPDATE services SET desc_ar = 'شخصين في الغرفة، والغرفة بحمام، ولازم يكونوا نفس النوع (رجال مع رجال، سيدات مع سيدات)',
                    desc_en = 'Two people in the room, with its own bathroom, same gender (men with men, women with women).'
WHERE code = 'ch2';


-- 017: the Nursing card gets its own photo (nurse placing an IV cannula); the
-- care team card keeps the team photo.
UPDATE categories SET image = 'assets/images/ai/nurse_iv.jpg' WHERE code = 'care_nurse';
