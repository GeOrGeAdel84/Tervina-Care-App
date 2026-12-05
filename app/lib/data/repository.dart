import 'package:flutter/material.dart';
import 'api_client.dart';

class ServiceCategory {
  final String id, nameAr, nameEn, descAr, descEn;
  final IconData icon;
  final String imagePath;
  /// True when opening it first shows sub-categories (for example Doctor visit: Specialist, Consultant).
  final bool hasChildren;
  const ServiceCategory(this.id, this.nameAr, this.nameEn, this.descAr, this.descEn, this.icon,
      {this.imagePath = '', this.hasChildren = false});
  String name(bool ar) => ar ? nameAr : nameEn;
  String desc(bool ar) => ar ? descAr : descEn;
}

class ServiceItem {
  final String id, categoryId, nameAr, nameEn, descAr, descEn;
  const ServiceItem(this.id, this.categoryId, this.nameAr, this.nameEn, this.descAr, this.descEn, [this.imagePath]);
  final String? imagePath;
  String name(bool ar) => ar ? nameAr : nameEn;
  String desc(bool ar) => ar ? descAr : descEn;
}

enum RequestStatus { review, quoted, accepted, done, declined }

class ServiceRequest {
  final String id, serviceNameAr, serviceNameEn, patientName, phone, address;
  final RequestStatus status;
  final String createdLabel;
  final double? price;
  final String? visitTimeAr, visitTimeEn;
  final String landmark, floor, apartment, symptoms, notes, preferredTime;
  final bool hasLocation;
  final List<String> fileNames;
  /// Exact server status (new, quoted, confirmed, on_way, done, declined, cancelled); '' = derive from [status].
  final String stage;
  final String refundState, cancelReason; // refundState: none | requested | refunded
  /// Who cancelled: 'staff' or 'customer'. Empty when nobody cancelled.
  final String cancelledBy;
  /// For care-team orders: 'male' or 'female'. Empty otherwise.
  final String caregiverGender;
  /// For shared care-home rooms: the patient's gender, 'male' or 'female'.
  final String patientGender;
  const ServiceRequest({
    required this.id, required this.serviceNameAr, required this.serviceNameEn,
    required this.patientName, required this.phone, required this.address,
    required this.status, required this.createdLabel,
    this.price, this.visitTimeAr, this.visitTimeEn,
    this.landmark = '', this.floor = '', this.apartment = '', this.preferredTime = '', this.symptoms = '', this.notes = '', this.hasLocation = false, this.fileNames = const [],
    this.stage = '', this.refundState = 'none', this.cancelReason = '', this.cancelledBy = '', this.caregiverGender = '', this.patientGender = '',
  });
}

/// Repository contract. The UI only talks to this, so swapping the mock
/// for the live API is a one-line change in main.dart.
abstract class CareRepository {
  Future<List<ServiceCategory>> categories();
  /// The sub-categories of a category whose [ServiceCategory.hasChildren] is true.
  Future<List<ServiceCategory>> subcategories(String categoryId);
  Future<List<ServiceItem>> servicesFor(String categoryId);
  Future<ServiceItem> service(String id);
  /// Newest first, one page at a time (20 by default). Ask for the next page with [offset].
  Future<List<ServiceRequest>> myRequests({int offset = 0, int limit = 20});
  Future<ServiceRequest> request(String id);
  Future<String> submitRequest(Map<String, String> fields);
  Future<void> respondToQuote(String requestId, bool accept);

  /// The customer cancels their own request while it is still waiting for approval.
  Future<void> cancelRequest(String requestId, String reason);
  Future<String> requestLoginCode(String phone);
  Future<bool> verifyLoginCode(String phone, String code);
}

/// The repository the screens use for requests. Set once in main().
CareRepository appRepo = MockCareRepository();

const _iconByName = <String, IconData>{
  'medical_information': Icons.medical_information,
  'local_hospital': Icons.local_hospital,
  'medical_services': Icons.medical_services,
  'elderly': Icons.elderly,
  'radar': Icons.radar,
  'home_work': Icons.home_work,
  'science': Icons.science,
  'accessibility_new': Icons.accessibility_new,
  'monitor_heart': Icons.monitor_heart,
};

RequestStatus _statusFromApi(String s) => switch (s) {
      'new' => RequestStatus.review,
      'quoted' => RequestStatus.quoted,
      'confirmed' || 'on_way' => RequestStatus.accepted,
      'done' => RequestStatus.done,
      _ => RequestStatus.declined, // declined by the customer, cancelled by staff
    };

/// Talks to the FastAPI backend (backend/ folder). Turn on with API_MODE=real.
class ApiCareRepository implements CareRepository {
  final String baseUrl;
  ApiCareRepository(this.baseUrl) {
    api.baseUrl = baseUrl;
  }

  // Catalog changes rarely: keep it in memory for 10 minutes (the server also caches it and sends ETags).
  // If the network fails while we hold an older copy, show the old copy instead of an error.
  static const _catalogTtl = Duration(minutes: 10);
  final _cache = <String, ({DateTime at, Object data})>{};

  Future<T> _cached<T extends Object>(String key, Future<T> Function() load) async {
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < _catalogTtl) return hit.data as T;
    try {
      final data = await load();
      _cache[key] = (at: DateTime.now(), data: data);
      return data;
    } catch (_) {
      if (hit != null) return hit.data as T;
      rethrow;
    }
  }

  /// Forget the cached catalog (pull to refresh, or after an admin changes prices).
  void clearCatalogCache() => _cache.clear();

  ServiceItem _service(Map j) => ServiceItem(j['id'] as String, j['category_id'] as String, j['name_ar'] as String,
      j['name_en'] as String, j['desc_ar'] as String, j['desc_en'] as String, (j['image'] as String).isEmpty ? null : j['image'] as String);

  @override
  Future<List<ServiceCategory>> categories() => _cached('categories', () async {
        final list = await api.get('/api/categories') as List;
        return [
          for (final j in list.cast<Map>())
            ServiceCategory(j['id'] as String, j['name_ar'] as String, j['name_en'] as String, j['desc_ar'] as String,
                j['desc_en'] as String, _iconByName[j['icon']] ?? Icons.medical_services,
                imagePath: j['image'] as String, hasChildren: j['has_children'] == true),
        ];
      });

  @override
  Future<List<ServiceCategory>> subcategories(String categoryId) => _cached('children:$categoryId', () async {
        final list = await api.get('/api/categories/$categoryId/children') as List;
        return [
          for (final j in list.cast<Map>())
            ServiceCategory(j['id'] as String, j['name_ar'] as String, j['name_en'] as String, j['desc_ar'] as String,
                j['desc_en'] as String, _iconByName[j['icon']] ?? Icons.medical_services,
                imagePath: j['image'] as String),
        ];
      });

  @override
  Future<List<ServiceItem>> servicesFor(String categoryId) => _cached('cat:$categoryId', () async {
        final list = await api.get('/api/categories/$categoryId/services') as List;
        return [for (final j in list.cast<Map>()) _service(j)];
      });

  @override
  Future<ServiceItem> service(String id) => _cached('svc:$id', () async => _service(await api.get('/api/services/$id') as Map));

  ServiceRequest _request(Map j) {
    final visit = j['visit_time'] as String?;
    return ServiceRequest(
      id: j['id'] as String,
      serviceNameAr: j['service_name_ar'] as String,
      serviceNameEn: j['service_name_en'] as String,
      patientName: j['patient_name'] as String,
      phone: j['phone'] as String,
      address: j['address'] as String,
      status: _statusFromApi(j['status'] as String),
      createdLabel: (j['created_at'] as String).substring(0, 10),
      price: (j['price'] as num?)?.toDouble(),
      visitTimeAr: visit,
      visitTimeEn: visit,
      landmark: (j['landmark'] ?? '') as String,
      preferredTime: (j['preferred_time'] ?? '') as String,
      floor: (j['floor'] ?? '') as String,
      apartment: (j['apartment'] ?? '') as String,
      symptoms: (j['symptoms'] ?? '') as String,
      caregiverGender: (j['caregiver_gender'] ?? '') as String,
      patientGender: (j['patient_gender'] ?? '') as String,
      notes: (j['notes'] ?? '') as String,
      hasLocation: j['lat'] != null && j['lng'] != null,
      fileNames: [for (final f in (j['files'] as List? ?? const [])) ((f as Map)['name'] ?? '') as String],
      stage: j['status'] as String,
      refundState: (j['refund_state'] ?? 'none') as String,
      cancelReason: (j['cancel_reason'] ?? '') as String,
      cancelledBy: (j['cancelled_by'] ?? '') as String,
    );
  }

  @override
  Future<List<ServiceRequest>> myRequests({int offset = 0, int limit = 20}) async {
    if (api.token == null) return const [];
    final list = await api.get('/api/requests', {'limit': '$limit', 'offset': '$offset'}) as List;
    return [for (final j in list.cast<Map>()) _request(j)];
  }

  @override
  Future<ServiceRequest> request(String id) async => _request(await api.get('/api/requests/$id') as Map);

  /// Fields: service_id, patient_name, phone, address, landmark, symptoms, notes. Returns the request reference.
  @override
  Future<String> submitRequest(Map<String, String> fields) async {
    final r = await api.post('/api/requests', fields) as Map;
    return r['id'] as String;
  }

  @override
  Future<void> respondToQuote(String requestId, bool accept) async {
    await api.post('/api/requests/$requestId/quote/respond', {'accept': accept});
  }

  @override
  Future<void> cancelRequest(String requestId, String reason) async {
    await api.post('/api/requests/$requestId/cancel', {'reason': reason});
  }

  @override
  Future<String> requestLoginCode(String phone) => throw UnsupportedError('Customers sign in with phone and password');
  @override
  Future<bool> verifyLoginCode(String phone, String code) => throw UnsupportedError('Customers sign in with phone and password');
}

class MockCareRepository implements CareRepository {
  static const categoriesSeed = <ServiceCategory>[
    ServiceCategory('visit', 'زيارة طبيب', 'Doctor visit', 'كشف منزلي بطبيب أخصائي أو استشاري', 'Home visit by a specialist or consultant', Icons.medical_information, imagePath: 'assets/images/ai/cat_gp.jpg', hasChildren: true),
    ServiceCategory('careteam', 'فريق رعاية طبية', 'Medical care team', 'مرافق، مساعد تمريض، تمريض، أو تمريض رعاية مركزة في البيت', 'Companion, nursing assistant, nurse or intensive-care nurse at home', Icons.medical_services, imagePath: 'assets/images/ai/cat_nursing.jpg', hasChildren: true),
    ServiceCategory('carehome', 'دار مسنين تيرفينا', 'Tervina Care Home', 'إقامة كاملة برعاية طبية وتمريضية على مدار الساعة', 'Full stay with round-the-clock medical and nursing care', Icons.elderly, imagePath: 'assets/images/ai/cat_carehome.jpg'),
    ServiceCategory('radiology', 'الأشعة', 'Radiology', 'X-ray، سونار، إيكو، دوبلر', 'X-ray, ultrasound, echo, Doppler', Icons.radar, imagePath: 'assets/images/ai/cat_radiology.jpg'),
    ServiceCategory('homeexams', 'الفحوصات المنزلية', 'Home examinations', 'رسم قلب في المنزل', 'ECG at home', Icons.home_work, imagePath: 'assets/images/ai/cat_homeexams.jpg'),
    ServiceCategory('lab', 'المعمل والتحاليل', 'Lab and tests', 'سحب تحاليل وعينات من المنزل', 'Lab tests and samples collected at home', Icons.science, imagePath: 'assets/images/ai/cat_lab.jpg'),
    ServiceCategory('physio', 'العلاج الطبيعي', 'Physiotherapy', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and mobility rehabilitation sessions', Icons.accessibility_new, imagePath: 'assets/images/ai/cat_physio.jpg', hasChildren: true),
    ServiceCategory('equipment', 'الأجهزة الطبية', 'Medical equipment', 'شراء أو تأجير الأجهزة الطبية', 'Buy or rent medical equipment', Icons.monitor_heart, imagePath: 'assets/images/ai/cat_equipment.jpg'),
    ServiceCategory('ambulance', 'اطلب إسعاف', 'Ambulance', 'سيارة إسعاف في أسرع وقت', 'An ambulance as fast as possible', Icons.emergency, imagePath: 'assets/images/ai/amb.jpg'),
  ];

  static const subcategoriesSeed = <ServiceCategory>[
    ServiceCategory('visit_specialist', 'أخصائي', 'Specialist', 'اختار التخصص', 'Pick a specialty', Icons.local_hospital, imagePath: 'assets/images/ai/s1.jpg'),
    ServiceCategory('visit_consultant', 'استشاري', 'Consultant', 'اختار التخصص', 'Pick a specialty', Icons.local_hospital, imagePath: 'assets/images/ai/s6.jpg'),
    ServiceCategory('care_nurse', 'تمريض', 'Nursing', 'الحقن والمحاليل، الجروح والغرز، تمريض الأطفال، القسطرة وغيرها', 'Injections, IV, wounds, pediatric nursing, catheters and more', Icons.medical_services, imagePath: 'assets/images/ai/care_nurse_male.jpg'),
    ServiceCategory('care_icu', 'تمريض رعاية مركزة', 'Intensive-care nursing', 'رعاية الحالات الحرجة والمتصلين بأجهزة في البيت', 'Care for critical patients and those on devices at home', Icons.monitor_heart, imagePath: 'assets/images/ai/n5.jpg'),
    ServiceCategory('care_assistant', 'مساعد تمريض', 'Nursing assistant', 'رعاية شخصية ومتابعة العلامات الحيوية وإعطاء الدواء بالفم', 'Personal care, vital signs and oral medication', Icons.medical_services, imagePath: 'assets/images/ai/cat_elderly.jpg'),
    ServiceCategory('care_companion', 'مرافق أو جليس', 'Companion or sitter', 'مرافقة ومتابعة ومساعدة يومية، من غير إجراءات تمريضية', 'Company, follow-up and daily help, no nursing procedures', Icons.elderly, imagePath: 'assets/images/ai/companion_sitter.jpg'),
    ServiceCategory('physio_specialist', 'أخصائي علاج طبيعي', 'Physiotherapy specialist', 'جلسات تأهيل حركي مع أخصائي', 'Rehabilitation sessions with a specialist', Icons.accessibility_new, imagePath: 'assets/images/ai/p1.jpg'),
    ServiceCategory('physio_consultant', 'استشاري علاج طبيعي', 'Physiotherapy consultant', 'تقييم وخطة علاج مع استشاري', 'Assessment and a treatment plan with a consultant', Icons.accessibility_new, imagePath: 'assets/images/ai/p2.jpg'),
  ];

  static const servicesSeed = <ServiceItem>[
    ServiceItem('n1', 'care_nurse', 'الحقن والمحاليل', 'Injections and IV fluids', 'تركيب كانيولا، محلول وريدي، حقن عضلي ووريدي، اختبار حساسية', 'Cannula placement, IV fluids, intramuscular and intravenous injections, allergy tests', 'assets/images/ai/n1.jpg'),
    ServiceItem('n2', 'care_nurse', 'الجروح والغرز', 'Wounds and stitches', 'غيار، فك غرز، غيارات القدم السكري، تنظيف بجهاز الفاكيوم', 'Dressings, stitch removal, diabetic foot dressings, vacuum-device cleaning', 'assets/images/ai/n2.jpg'),
    ServiceItem('n3', 'care_nurse', 'تمريض الأطفال', 'Pediatric nursing', 'تشفيط البلغم، تنظيف الأنف', 'Phlegm suction, nasal cleaning', 'assets/images/ai/n3.jpg'),
    ServiceItem('n4', 'care_nurse', 'تركيب القسطرة البولية', 'Urinary catheter placement', 'تحت إشراف طبيب متخصص', 'Under the supervision of a specialist doctor', 'assets/images/ai/n4.jpg'),
    ServiceItem('n5', 'care_nurse', 'خدمات تمريضية أخرى', 'Other nursing services', 'تشفيط، تغيير أنبوبة التغذية، جلسة نيبوليزر، جلسة أكسجين، مساج ليمفاوي', 'Suction, feeding tube change, nebulizer session, oxygen session, lymphatic massage', 'assets/images/ai/n5.jpg'),
    ServiceItem('cc1', 'care_companion', 'مرافق أو جليس', 'Companion or sitter', 'يرافق المريض أو كبير السن ويفضل جنبه:\n• الجلوس والمؤانسة ومتابعة حالته\n• مساعدته في الأكل والشرب والحركة داخل البيت\n• تذكيره بمواعيد الدواء\n• مرافقته للمستشفى أو العيادة أو الفحوصات\n• لا يقوم بإجراءات تمريضية', 'Keeps the patient or senior company: sitting and follow-up, help with eating, drinking and moving around, medicine reminders, going with them to hospital or clinic. No nursing procedures.', 'assets/images/ai/companion_sitter.jpg'),
    ServiceItem('ca1', 'care_assistant', 'مساعد تمريض', 'Nursing assistant', 'رعاية شخصية ومتابعة بسيطة تحت إشراف الطبيب:\n• المساعدة في الاستحمام والنظافة الشخصية وتغيير الملابس\n• تغيير وضع المريض للوقاية من قرح الفراش\n• قياس الضغط والنبض والحرارة والسكر وتسجيلها\n• إعطاء الأدوية بالفم حسب الجدول\n• مساعدة التمريض في الرعاية اليومية', 'Personal care and simple follow-up under the doctor: bathing and hygiene, repositioning to prevent bed sores, blood pressure, pulse, temperature and sugar readings, oral medicine on schedule.', 'assets/images/ai/cat_elderly.jpg'),
    ServiceItem('ci1', 'care_icu', 'تمريض رعاية مركزة', 'Intensive-care nursing', 'رعاية الحالات الحرجة في البيت:\n• متابعة جهاز التنفس والأكسجين وتغيير الأجهزة\n• الشفط والتغذية بالأنبوبة والقسطرة\n• مراقبة مستمرة للعلامات الحيوية والمحاليل والحقن الوريدية\n• التعامل مع الطوارئ بالتنسيق مع الطبيب المعالج\n• رعاية ما بعد العمليات والمرضى المتصلين بأجهزة', 'Care for critical patients at home: ventilator and oxygen follow-up, suction, tube feeding and catheters, continuous monitoring of vitals and IV therapy, emergencies with the treating doctor.', 'assets/images/ai/n5.jpg'),
    ServiceItem('ch1', 'carehome', 'غرفة فردي VIP', 'VIP single room', 'غرفة خاصة لشخص واحد:\n• تلفزيون وتحكم في الإضاءة\n• راحة وخصوصية كاملة', 'A private room for one person: TV, own light control, full comfort and privacy.', 'assets/images/ai/ch1.jpg'),
    ServiceItem('ch2', 'carehome', 'سرير في غرفة زوجي', 'Bed in a double room', 'شخصين في الغرفة، والغرفة بحمام، ولازم يكونوا نفس النوع (رجال مع رجال، سيدات مع سيدات)', 'Two people in the room, with its own bathroom, same gender (men with men, women with women).', 'assets/images/ai/ch2.jpg'),
    ServiceItem('ch3', 'carehome', 'سرير في غرفة ثلاثي', 'Bed in a triple room', 'سرير في غرفة من ٣ أسرّة، لنفس النوع', 'One bed in a 3-bed room, same gender.', 'assets/images/ai/ch3.jpg'),
    ServiceItem('ch4', 'carehome', 'سرير في غرفة رباعي', 'Bed in a quad room', 'سرير في غرفة من ٤ أسرّة، لنفس النوع', 'One bed in a 4-bed room, same gender.', 'assets/images/ai/ch4.jpg'),
    ServiceItem('l1', 'lab', 'عينة وريدية', 'Venous sample', 'جميع العينات الطبية', 'All medical samples', 'assets/images/ai/l1.jpg'),
    ServiceItem('l2', 'lab', 'عينة شريانية', 'Arterial sample', 'غازات بالدم (ABG)', 'Blood gases (ABG)', 'assets/images/ai/l2.jpg'),
    ServiceItem('p1', 'physio_specialist', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'جلسات علاج طبيعي وتأهيل حركي في البيت مع أخصائي', 'Physiotherapy and mobility rehab sessions at home with a specialist', 'assets/images/ai/p1.jpg'),
    ServiceItem('p2', 'physio_consultant', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'تقييم وخطة علاج وجلسات مع استشاري علاج طبيعي', 'Assessment, treatment plan and sessions with a physiotherapy consultant', 'assets/images/ai/p2.jpg'),
    ServiceItem('s1', 'visit_specialist', 'أخصائي باطنة عامة', 'Specialist General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s1.jpg'),
    ServiceItem('s2', 'visit_specialist', 'أخصائي جراحة عامة', 'Specialist General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s2.jpg'),
    ServiceItem('s3', 'visit_specialist', 'أخصائي نساء وتوليد', 'Specialist Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s3.jpg'),
    ServiceItem('s4', 'visit_specialist', 'أخصائي أطفال', 'Specialist Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s4.jpg'),
    ServiceItem('s5', 'visit_specialist', 'أخصائي عظام', 'Specialist Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s5.jpg'),
    ServiceItem('s6', 'visit_specialist', 'أخصائي القلب والأوعية الدموية', 'Specialist Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s6.jpg'),
    ServiceItem('s7', 'visit_specialist', 'أخصائي صدر', 'Specialist Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s7.jpg'),
    ServiceItem('s8', 'visit_specialist', 'أخصائي جراحة مخ وأعصاب', 'Specialist Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s8.jpg'),
    ServiceItem('s9', 'visit_specialist', 'أخصائي جراحة المسالك البولية', 'Specialist Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s9.jpg'),
    ServiceItem('s11', 'visit_specialist', 'أخصائي أنف وأذن وحنجرة', 'Specialist Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s11.jpg'),
    ServiceItem('cs1', 'visit_consultant', 'استشاري باطنة عامة', 'Consultant General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s1.jpg'),
    ServiceItem('cs2', 'visit_consultant', 'استشاري جراحة عامة', 'Consultant General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s2.jpg'),
    ServiceItem('cs3', 'visit_consultant', 'استشاري نساء وتوليد', 'Consultant Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s3.jpg'),
    ServiceItem('cs4', 'visit_consultant', 'استشاري أطفال', 'Consultant Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s4.jpg'),
    ServiceItem('cs5', 'visit_consultant', 'استشاري عظام', 'Consultant Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s5.jpg'),
    ServiceItem('cs6', 'visit_consultant', 'استشاري القلب والأوعية الدموية', 'Consultant Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s6.jpg'),
    ServiceItem('cs7', 'visit_consultant', 'استشاري صدر', 'Consultant Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s7.jpg'),
    ServiceItem('cs8', 'visit_consultant', 'استشاري جراحة مخ وأعصاب', 'Consultant Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s8.jpg'),
    ServiceItem('cs9', 'visit_consultant', 'استشاري جراحة المسالك البولية', 'Consultant Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s9.jpg'),
    ServiceItem('cs11', 'visit_consultant', 'استشاري أنف وأذن وحنجرة', 'Consultant Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/s11.jpg'),
    ServiceItem('c1', 'visit_consultant', 'استشاري جراحة القلب والصدر', 'Consultant Cardiothoracic surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/c1.jpg'),
    ServiceItem('c2', 'visit_consultant', 'استشاري جراحة الأوعية الدموية', 'Consultant Vascular surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/c2.jpg'),
    ServiceItem('c3', 'visit_consultant', 'استشاري الأورام', 'Consultant Oncology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/c3.jpg'),
    ServiceItem('c4', 'visit_consultant', 'استشاري جراحة التجميل والحروق', 'Consultant Plastic and burns surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/c4.jpg'),
    ServiceItem('c5', 'visit_consultant', 'استشاري أمراض الدم', 'Consultant Hematology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/ai/c5.jpg'),
    ServiceItem('r1', 'radiology', 'أشعة عادية (أشعة سينية)', 'X-ray', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r1.jpg'),
    ServiceItem('r2', 'radiology', 'سونار (موجات فوق صوتية)', 'Ultrasound (sonography)', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r2.jpg'),
    ServiceItem('r3', 'radiology', 'دوبلر (موجات صوتية على الأوعية الدموية)', 'Doppler (vascular ultrasound)', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r3.jpg'),
    ServiceItem('r4', 'radiology', 'إيكو (موجات صوتية على القلب)', 'Echo (echocardiography)', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/ai/r4.jpg'),
    ServiceItem('x2', 'homeexams', 'عمل رسم قلب منزلي', 'ECG at home', 'فني بيجي البيت ويعمل الرسم وتسليمه للطبيب', 'A technician comes to the home, does the ECG and hands it to the doctor', 'assets/images/ai/x2.jpg'),
    ServiceItem('x3', 'homeexams', 'إيجار رسم القلب', 'Rent an ECG device', 'جهاز رسم قلب للإيجار مع شرح طريقة الاستخدام', 'An ECG device for rent, with instructions on how to use it', 'assets/images/ai/ecg_rent.jpg'),
    ServiceItem('q1', 'equipment', 'شراء', 'Buy', 'معرض البتول للمستلزمات والأجهزة الطبية', 'El-Batoul medical supplies showroom', 'assets/images/ai/q1.jpg'),
    ServiceItem('q2', 'equipment', 'تأجير', 'Rent', 'أجهزة تنفس وأكسجين ومستلزمات طبية للإيجار', 'Breathing and oxygen equipment and medical supplies for rent', 'assets/images/ai/q2.jpg'),
    ServiceItem('amb1', 'ambulance', 'طلب سيارة إسعاف', 'Request an ambulance', 'اطلب سيارة إسعاف في أسرع وقت، وبنحدد معاك التفاصيل: الحالة، المكان، والمستشفى', 'Request an ambulance as fast as possible; we agree the details with you: the case, the place and the hospital', 'assets/images/ai/amb.jpg'),
  ];

  static final requestsSeed = <ServiceRequest>[
    const ServiceRequest(
      id: 'r1', serviceNameAr: 'زيارة تمريض', serviceNameEn: 'Nursing visit',
      patientName: 'الحاج محمود', phone: '01000000000', address: 'الزيتون، القاهرة',
      status: RequestStatus.quoted, createdLabel: '2026-11-30',
      price: 450, visitTimeAr: 'بكرة ١٠ صباحًا', visitTimeEn: 'Tomorrow 10 AM',
    ),
    const ServiceRequest(
      id: 'r2', serviceNameAr: 'قياس علامات حيوية', serviceNameEn: 'Vital signs check',
      patientName: 'الحاجة كريمة', phone: '01000000000', address: 'الزيتون، القاهرة',
      status: RequestStatus.review, createdLabel: '2026-11-29',
      landmark: 'جنب مسجد النور', floor: '٣', apartment: '١٢', symptoms: 'ارتفاع ضغط من يومين', notes: 'الدور الثالث', hasLocation: true, fileNames: ['prescription.jpg'],
    ),
    const ServiceRequest(
      id: 'r3', serviceNameAr: 'رعاية يومية لمسن', serviceNameEn: 'Daily elderly care',
      patientName: 'الحاج سيد', phone: '01000000000', address: 'الزيتون، القاهرة',
      status: RequestStatus.done, createdLabel: '2026-11-25',
      price: 1200, visitTimeAr: 'السبت ٩ صباحًا', visitTimeEn: 'Saturday 9 AM',
    ),
  ];

  @override
  Future<List<ServiceCategory>> categories() async => categoriesSeed;
  static const _childPrefixes = {'visit': 'visit_', 'careteam': 'care_', 'physio': 'physio_'};
  @override
  Future<List<ServiceCategory>> subcategories(String categoryId) async {
    final p = _childPrefixes[categoryId];
    return p == null ? const <ServiceCategory>[] : subcategoriesSeed.where((c) => c.id.startsWith(p)).toList();
  }
  @override
  Future<List<ServiceItem>> servicesFor(String categoryId) async =>
      servicesSeed.where((s) => s.categoryId == categoryId).toList();
  @override
  Future<ServiceItem> service(String id) async => servicesSeed.firstWhere((s) => s.id == id);
  @override
  Future<List<ServiceRequest>> myRequests({int offset = 0, int limit = 20}) async =>
      requestsSeed.skip(offset).take(limit).toList();
  @override
  Future<ServiceRequest> request(String id) async => requestsSeed.firstWhere((r) => r.id == id);
  @override
  Future<String> submitRequest(Map<String, String> fields) async => 'new-request-id';
  @override
  Future<void> respondToQuote(String requestId, bool accept) async {}
  @override
  Future<void> cancelRequest(String requestId, String reason) async {}
  @override
  Future<String> requestLoginCode(String phone) async => '1234';
  @override
  Future<bool> verifyLoginCode(String phone, String code) async => true;
}
