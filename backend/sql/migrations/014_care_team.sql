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
