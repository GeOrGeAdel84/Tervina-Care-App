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
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs10',id,'استشاري جلدية','Consultant Dermatology','طلب كشف منزلي','Request a home visit','assets/images/ai/s10.jpg',10 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'cs11',id,'استشاري أنف وأذن وحنجرة','Consultant Ear, nose and throat','طلب كشف منزلي','Request a home visit','assets/images/ai/s11.jpg',11 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c1',id,'استشاري جراحة القلب والصدر','Consultant Cardiothoracic surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',12 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c2',id,'استشاري جراحة الأوعية الدموية','Consultant Vascular surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',13 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c3',id,'استشاري الأورام','Consultant Oncology','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',14 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c4',id,'استشاري جراحة التجميل والحروق','Consultant Plastic and burns surgery','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',15 FROM categories WHERE code='visit_consultant';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order) SELECT 'c5',id,'استشاري أمراض الدم','Consultant Hematology','استشاري فقط','Consultant only','assets/images/ai/cat_specialists.jpg',16 FROM categories WHERE code='visit_consultant';

INSERT IGNORE INTO schema_migrations (version) VALUES ('013_doctor_visit');
