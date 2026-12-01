"""Service catalog seed. Generated from app/lib/data/repository.dart (the mock catalog).

Edit prices/quotes in the database, not here. Re-running the seed only adds missing rows.
"""

CATEGORIES = [
    # code, name_ar, name_en, desc_ar, desc_en, icon, image
    ('gp', 'طبيب ممارس عام', 'General practitioner', 'كشف منزلي بطبيب ممارس عام', 'Home visit by a general practitioner', 'medical_information', 'assets/images/ai/cat_gp.jpg'),
    ('specialists', 'طبيب أخصائي أو استشاري', 'Specialist or consultant', 'كشف منزلي بطبيب أخصائي أو استشاري', 'Home visit by a specialist or consultant', 'local_hospital', 'assets/images/ai/cat_specialists.jpg'),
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
    ('g1', 'gp', 'كشف منزلي', 'Home visit', 'طلب كشف منزلي بطبيب ممارس عام', 'Request a home visit by a general practitioner', 'assets/images/ai/g1.jpg'),
    ('el1', 'elderly', 'الرعاية التمريضية للمرضى وكبار السن', 'Nursing care for patients and seniors', 'رعاية تمريضية للمرضى وكبار السن في البيت', 'Nursing care for patients and seniors at home', 'assets/images/ai/el1.jpg'),
    ('l1', 'lab', 'سحب تحاليل وعينات من المنزل', 'Home lab sampling', 'سحب التحاليل والعينات من المنزل', 'Lab tests and samples collected at home', 'assets/images/ai/l1.jpg'),
    ('p1', 'physio', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'جلسات علاج طبيعي وتأهيل حركي في البيت', 'Physiotherapy and mobility rehab sessions at home', 'assets/images/ai/p1.jpg'),
    ('s1', 'specialists', 'باطنة عامة', 'General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s1.jpg'),
    ('s2', 'specialists', 'جراحة عامة', 'General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s2.jpg'),
    ('s3', 'specialists', 'نساء وتوليد', 'Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s3.jpg'),
    ('s4', 'specialists', 'أطفال', 'Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s4.jpg'),
    ('s5', 'specialists', 'عظام', 'Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s5.jpg'),
    ('s6', 'specialists', 'القلب والأوعية الدموية', 'Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s6.jpg'),
    ('s7', 'specialists', 'صدر', 'Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s7.jpg'),
    ('s8', 'specialists', 'جراحة مخ وأعصاب', 'Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s8.jpg'),
    ('s9', 'specialists', 'جراحة المسالك البولية', 'Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s9.jpg'),
    ('s10', 'specialists', 'جلدية', 'Dermatology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s10.jpg'),
    ('s11', 'specialists', 'أنف وأذن وحنجرة', 'Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s11.jpg'),
    ('r1', 'radiology', 'X-ray', 'X-ray', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r1.jpg'),
    ('r2', 'radiology', 'سونار', 'Ultrasound', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r2.jpg'),
    ('r3', 'radiology', 'دوبلر', 'Doppler', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r3.jpg'),
    ('r4', 'radiology', 'إيكو', 'Echo', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r4.jpg'),
    ('x2', 'homeexams', 'رسم قلب منزلي', 'Home ECG', 'طلب الفحص في المنزل', 'Request this exam at home', 'assets/images/ai/x2.jpg'),
    ('q1', 'equipment', 'شراء', 'Buy', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/ai/q1.jpg'),
    ('q2', 'equipment', 'تأجير', 'Rent', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/ai/q2.jpg'),
]
