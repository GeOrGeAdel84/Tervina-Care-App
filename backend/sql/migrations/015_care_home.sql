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
