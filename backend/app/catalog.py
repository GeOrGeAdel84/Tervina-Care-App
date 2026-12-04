"""Service catalog seed. Generated from app/lib/data/repository.dart (the mock catalog).

Edit prices/quotes in the database, not here. Re-running the seed only adds missing rows.
"""

CATEGORIES = [
    # code, name_ar, name_en, desc_ar, desc_en, icon, image[, parent_code]
    ('visit', 'زيارة طبيب', 'Doctor visit', 'كشف منزلي بطبيب أخصائي أو استشاري', 'Home visit by a specialist or consultant', 'medical_information', 'assets/images/ai/cat_gp.jpg'),
    ('visit_specialist', 'أخصائي', 'Specialist', 'اختار التخصص', 'Pick a specialty', 'local_hospital', 'assets/images/ai/s1.jpg', 'visit'),
    ('visit_consultant', 'استشاري', 'Consultant', 'اختار التخصص', 'Pick a specialty', 'local_hospital', 'assets/images/ai/s6.jpg', 'visit'),
    ('nursing', 'تمريض منزلي خاص', 'Private home nursing', 'تمريض محترف في البيت، زيارة أو إقامة', 'Professional nursing at home, visits or stays', 'medical_services', 'assets/images/ai/cat_nursing.jpg'),
    ('elderly', 'رعاية المرضى وكبار السن', 'Patient and elderly care', 'خدمات الرعاية التمريضية للمرضى وكبار السن', 'Nursing care for patients and seniors', 'elderly', 'assets/images/ai/cat_elderly.jpg'),
    ('radiology', 'الأشعة', 'Radiology', 'X-ray، سونار، إيكو، دوبلر', 'X-ray, ultrasound, echo, Doppler', 'radar', 'assets/images/ai/cat_radiology.jpg'),
    ('homeexams', 'الفحوصات المنزلية', 'Home examinations', 'رسم قلب في المنزل', 'ECG at home', 'home_work', 'assets/images/ai/cat_homeexams.jpg'),
    ('lab', 'المعمل والتحاليل', 'Lab and tests', 'سحب تحاليل وعينات من المنزل', 'Lab tests and samples collected at home', 'science', 'assets/images/ai/cat_lab.jpg'),
    ('physio', 'العلاج الطبيعي', 'Physiotherapy', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and mobility rehabilitation sessions', 'accessibility_new', 'assets/images/ai/cat_physio.jpg'),
    ('equipment', 'الأجهزة الطبية', 'Medical equipment', 'شراء أو تأجير الأجهزة الطبية', 'Buy or rent medical equipment', 'monitor_heart', 'assets/images/ai/cat_equipment.jpg'),
]

SERVICES = [
    # code, category_code, name_ar, name_en, desc_ar, desc_en, image
    ('n1', 'nursing', 'الحقن والمحاليل', 'Injections and IV fluids', 'تركيب كانيولا، محلول وريدي، حقن عضلي ووريدي، اختبار حساسية', 'Cannula placement, IV fluids, intramuscular and intravenous injections, allergy tests', 'assets/images/ai/n1.jpg'),
    ('n2', 'nursing', 'الجروح والغرز', 'Wounds and stitches', 'غيار، فك غرز، غيارات القدم السكري، تنظيف بجهاز الفاكيوم', 'Dressings, stitch removal, diabetic foot dressings, vacuum-device cleaning', 'assets/images/ai/n2.jpg'),
    ('n3', 'nursing', 'تمريض الأطفال', 'Pediatric nursing', 'تشفيط البلغم، تنظيف الأنف', 'Phlegm suction, nasal cleaning', 'assets/images/ai/n3.jpg'),
    ('n4', 'nursing', 'تركيب القسطرة البولية', 'Urinary catheter placement', 'تحت إشراف طبيب متخصص', 'Under the supervision of a specialist doctor', 'assets/images/ai/n4.jpg'),
    ('n5', 'nursing', 'خدمات تمريضية أخرى', 'Other nursing services', 'تشفيط، تغيير أنبوبة التغذية، جلسة نيبوليزر، جلسة أكسجين، مساج ليمفاوي', 'Suction, feeding tube change, nebulizer session, oxygen session, lymphatic massage', 'assets/images/ai/n5.jpg'),
    ('el1', 'elderly', 'الرعاية التمريضية للمرضى وكبار السن', 'Nursing care for patients and seniors', 'رعاية تمريضية للمرضى وكبار السن في البيت', 'Nursing care for patients and seniors at home', 'assets/images/ai/el1.jpg'),
    ('l1', 'lab', 'سحب تحاليل وعينات من المنزل', 'Home lab sampling', 'سحب التحاليل والعينات من المنزل', 'Lab tests and samples collected at home', 'assets/images/ai/l1.jpg'),
    ('p1', 'physio', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'جلسات علاج طبيعي وتأهيل حركي في البيت', 'Physiotherapy and mobility rehab sessions at home', 'assets/images/ai/p1.jpg'),
    ('s1', 'visit_specialist', 'أخصائي باطنة عامة', 'Specialist General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s1.jpg'),
    ('s2', 'visit_specialist', 'أخصائي جراحة عامة', 'Specialist General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s2.jpg'),
    ('s3', 'visit_specialist', 'أخصائي نساء وتوليد', 'Specialist Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s3.jpg'),
    ('s4', 'visit_specialist', 'أخصائي أطفال', 'Specialist Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s4.jpg'),
    ('s5', 'visit_specialist', 'أخصائي عظام', 'Specialist Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s5.jpg'),
    ('s6', 'visit_specialist', 'أخصائي القلب والأوعية الدموية', 'Specialist Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s6.jpg'),
    ('s7', 'visit_specialist', 'أخصائي صدر', 'Specialist Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s7.jpg'),
    ('s8', 'visit_specialist', 'أخصائي جراحة مخ وأعصاب', 'Specialist Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s8.jpg'),
    ('s9', 'visit_specialist', 'أخصائي جراحة المسالك البولية', 'Specialist Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s9.jpg'),
    ('s10', 'visit_specialist', 'أخصائي جلدية', 'Specialist Dermatology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s10.jpg'),
    ('s11', 'visit_specialist', 'أخصائي أنف وأذن وحنجرة', 'Specialist Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s11.jpg'),
    ('cs1', 'visit_consultant', 'استشاري باطنة عامة', 'Consultant General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s1.jpg'),
    ('cs2', 'visit_consultant', 'استشاري جراحة عامة', 'Consultant General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s2.jpg'),
    ('cs3', 'visit_consultant', 'استشاري نساء وتوليد', 'Consultant Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s3.jpg'),
    ('cs4', 'visit_consultant', 'استشاري أطفال', 'Consultant Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s4.jpg'),
    ('cs5', 'visit_consultant', 'استشاري عظام', 'Consultant Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s5.jpg'),
    ('cs6', 'visit_consultant', 'استشاري القلب والأوعية الدموية', 'Consultant Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s6.jpg'),
    ('cs7', 'visit_consultant', 'استشاري صدر', 'Consultant Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s7.jpg'),
    ('cs8', 'visit_consultant', 'استشاري جراحة مخ وأعصاب', 'Consultant Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s8.jpg'),
    ('cs9', 'visit_consultant', 'استشاري جراحة المسالك البولية', 'Consultant Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s9.jpg'),
    ('cs10', 'visit_consultant', 'استشاري جلدية', 'Consultant Dermatology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s10.jpg'),
    ('cs11', 'visit_consultant', 'استشاري أنف وأذن وحنجرة', 'Consultant Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s11.jpg'),
    ('c1', 'visit_consultant', 'استشاري جراحة القلب والصدر', 'Consultant Cardiothoracic surgery', 'استشاري فقط', 'Consultant only', 'assets/images/ai/cat_specialists.jpg'),
    ('c2', 'visit_consultant', 'استشاري جراحة الأوعية الدموية', 'Consultant Vascular surgery', 'استشاري فقط', 'Consultant only', 'assets/images/ai/cat_specialists.jpg'),
    ('c3', 'visit_consultant', 'استشاري الأورام', 'Consultant Oncology', 'استشاري فقط', 'Consultant only', 'assets/images/ai/cat_specialists.jpg'),
    ('c4', 'visit_consultant', 'استشاري جراحة التجميل والحروق', 'Consultant Plastic and burns surgery', 'استشاري فقط', 'Consultant only', 'assets/images/ai/cat_specialists.jpg'),
    ('c5', 'visit_consultant', 'استشاري أمراض الدم', 'Consultant Hematology', 'استشاري فقط', 'Consultant only', 'assets/images/ai/cat_specialists.jpg'),
    ('r1', 'radiology', 'X-ray', 'X-ray', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r1.jpg'),
    ('r2', 'radiology', 'سونار', 'Ultrasound', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r2.jpg'),
    ('r3', 'radiology', 'دوبلر', 'Doppler', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r3.jpg'),
    ('r4', 'radiology', 'إيكو', 'Echo', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r4.jpg'),
    ('x2', 'homeexams', 'رسم قلب منزلي', 'Home ECG', 'طلب الفحص في المنزل', 'Request this exam at home', 'assets/images/ai/x2.jpg'),
    ('q1', 'equipment', 'شراء', 'Buy', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/ai/q1.jpg'),
    ('q2', 'equipment', 'تأجير', 'Rent', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/ai/q2.jpg'),
]
