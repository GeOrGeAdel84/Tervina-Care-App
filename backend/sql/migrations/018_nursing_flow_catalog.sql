-- 018: second round of content changes (the Dec 5 voice notes, items 1-12).
-- Idempotent: UPDATEs set values, INSERTs use INSERT IGNORE.

-- 2) Consultant specialties: their own photo each, and the same wording as the rest of the list.
UPDATE services SET desc_ar = 'طلب كشف منزلي', desc_en = 'Request a home visit', image = 'assets/images/ai/c1.jpg' WHERE code = 'c1';
UPDATE services SET desc_ar = 'طلب كشف منزلي', desc_en = 'Request a home visit', image = 'assets/images/ai/c2.jpg' WHERE code = 'c2';
UPDATE services SET desc_ar = 'طلب كشف منزلي', desc_en = 'Request a home visit', image = 'assets/images/ai/c3.jpg' WHERE code = 'c3';
UPDATE services SET desc_ar = 'طلب كشف منزلي', desc_en = 'Request a home visit', image = 'assets/images/ai/c4.jpg' WHERE code = 'c4';
UPDATE services SET desc_ar = 'طلب كشف منزلي', desc_en = 'Request a home visit', image = 'assets/images/ai/c5.jpg' WHERE code = 'c5';

-- 6) Radiology: the names as written in the booklet, medical name in brackets.
UPDATE services SET name_ar = 'أشعة عادية (أشعة سينية)', name_en = 'X-ray' WHERE code = 'r1';
UPDATE services SET name_ar = 'سونار (موجات فوق صوتية)', name_en = 'Ultrasound (sonography)' WHERE code = 'r2';
UPDATE services SET name_ar = 'دوبلر (موجات صوتية على الأوعية الدموية)', name_en = 'Doppler (vascular ultrasound)' WHERE code = 'r3';
UPDATE services SET name_ar = 'إيكو (موجات صوتية على القلب)', name_en = 'Echo (echocardiography)' WHERE code = 'r4';

-- 7) Lab: two sections, venous and arterial.
UPDATE services SET name_ar = 'عينة وريدية', name_en = 'Venous sample', desc_ar = 'جميع العينات الطبية', desc_en = 'All medical samples' WHERE code = 'l1';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order)
  SELECT 'l2', id, 'عينة شريانية', 'Arterial sample', 'غازات بالدم (ABG)', 'Blood gases (ABG)', 'assets/images/ai/l2.jpg', 2 FROM categories WHERE code = 'lab';

-- 11) Home exams: doing the ECG at home, or renting the device.
UPDATE services SET name_ar = 'عمل رسم قلب منزلي', name_en = 'ECG at home',
       desc_ar = 'فني بيجي البيت ويعمل الرسم وتسليمه للطبيب', desc_en = 'A technician comes to the home, does the ECG and hands it to the doctor'
 WHERE code = 'x2';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order)
  SELECT 'x3', id, 'إيجار رسم القلب', 'Rent an ECG device', 'جهاز رسم قلب للإيجار مع شرح طريقة الاستخدام', 'An ECG device for rent, with instructions on how to use it', 'assets/images/ai/ecg_rent.jpg', 2 FROM categories WHERE code = 'homeexams';

-- 8) Physiotherapy: specialist or consultant first, each with its own price.
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES
  ('physio_specialist','أخصائي علاج طبيعي','Physiotherapy specialist','جلسات تأهيل حركي مع أخصائي','Rehabilitation sessions with a specialist','accessibility_new','assets/images/ai/p1.jpg',1,'physio'),
  ('physio_consultant','استشاري علاج طبيعي','Physiotherapy consultant','تقييم وخطة علاج مع استشاري','Assessment and a treatment plan with a consultant','accessibility_new','assets/images/ai/p2.jpg',2,'physio');
UPDATE services SET category_id = (SELECT id FROM categories WHERE code = 'physio_specialist') WHERE code = 'p1';
UPDATE services SET desc_ar = 'جلسات علاج طبيعي وتأهيل حركي في البيت مع أخصائي', desc_en = 'Physiotherapy and mobility rehab sessions at home with a specialist' WHERE code = 'p1';
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order)
  SELECT 'p2', id, 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'تقييم وخطة علاج وجلسات مع استشاري علاج طبيعي', 'Assessment, treatment plan and sessions with a physiotherapy consultant', 'assets/images/ai/p2.jpg', 1 FROM categories WHERE code = 'physio_consultant';

-- 11) Ambulance request, as its own home card.
INSERT IGNORE INTO categories (code,name_ar,name_en,desc_ar,desc_en,icon,image,sort_order,parent_code) VALUES
  ('ambulance','اطلب إسعاف','Ambulance','سيارة إسعاف في أسرع وقت','An ambulance as fast as possible','emergency','assets/images/ai/amb.jpg',8,NULL);
INSERT IGNORE INTO services (code,category_id,name_ar,name_en,desc_ar,desc_en,image,sort_order)
  SELECT 'amb1', id, 'طلب سيارة إسعاف', 'Request an ambulance',
         'اطلب سيارة إسعاف في أسرع وقت، وبنحدد معاك التفاصيل: الحالة، المكان، والمستشفى',
         'Request an ambulance as fast as possible; we agree the details with you: the case, the place and the hospital',
         'assets/images/ai/amb.jpg', 1 FROM categories WHERE code = 'ambulance';

-- 9 + 12) Equipment: buy opens the Betoul showroom, rent opens the rental list; no "coming soon" text left.
UPDATE services SET desc_ar = 'معرض البتول للمستلزمات والأجهزة الطبية', desc_en = 'El-Batoul medical supplies showroom' WHERE code = 'q1';
UPDATE services SET desc_ar = 'أجهزة تنفس وأكسجين ومستلزمات طبية للإيجار', desc_en = 'Breathing and oxygen equipment and medical supplies for rent' WHERE code = 'q2';

INSERT IGNORE INTO schema_migrations (version) VALUES ('018_nursing_flow_catalog');
