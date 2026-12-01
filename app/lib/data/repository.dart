import 'package:flutter/material.dart';

class ServiceCategory {
  final String id, nameAr, nameEn, descAr, descEn;
  final IconData icon;
  final String imagePath;
  const ServiceCategory(this.id, this.nameAr, this.nameEn, this.descAr, this.descEn, this.icon,
      {this.imagePath = ''});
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
  const ServiceRequest({
    required this.id, required this.serviceNameAr, required this.serviceNameEn,
    required this.patientName, required this.phone, required this.address,
    required this.status, required this.createdLabel,
    this.price, this.visitTimeAr, this.visitTimeEn,
  });
}

/// Repository contract. The UI only talks to this, so swapping the mock
/// for the live API is a one-line change in main.dart.
abstract class CareRepository {
  Future<List<ServiceCategory>> categories();
  Future<List<ServiceItem>> servicesFor(String categoryId);
  Future<ServiceItem> service(String id);
  Future<List<ServiceRequest>> myRequests();
  Future<ServiceRequest> request(String id);
  Future<String> submitRequest(Map<String, String> fields);
  Future<void> respondToQuote(String requestId, bool accept);
  Future<String> requestLoginCode(String phone);
  Future<bool> verifyLoginCode(String phone, String code);
}

/// Stub for the FastAPI backend (api/ folder). Not wired yet on purpose:
/// base URL and auth token land here in the next phase.
class ApiCareRepository implements CareRepository {
  final String baseUrl;
  ApiCareRepository(this.baseUrl);
  @override
  Future<List<ServiceCategory>> categories() => throw UnimplementedError('GET $baseUrl/api/categories');
  @override
  Future<List<ServiceItem>> servicesFor(String categoryId) => throw UnimplementedError();
  @override
  Future<ServiceItem> service(String id) => throw UnimplementedError();
  @override
  Future<List<ServiceRequest>> myRequests() => throw UnimplementedError();
  @override
  Future<ServiceRequest> request(String id) => throw UnimplementedError();
  @override
  Future<String> submitRequest(Map<String, String> fields) => throw UnimplementedError();
  @override
  Future<void> respondToQuote(String requestId, bool accept) => throw UnimplementedError();
  @override
  Future<String> requestLoginCode(String phone) => throw UnimplementedError();
  @override
  Future<bool> verifyLoginCode(String phone, String code) => throw UnimplementedError();
}

class MockCareRepository implements CareRepository {
  static const categoriesSeed = <ServiceCategory>[
    ServiceCategory('gp', 'طبيب ممارس عام', 'General practitioner', 'كشف منزلي بطبيب ممارس عام', 'Home visit by a general practitioner', Icons.medical_information, imagePath: 'assets/images/services/vitals.jpg'),
    ServiceCategory('specialists', 'طبيب أخصائي أو استشاري', 'Specialist or consultant', 'كشف منزلي بطبيب أخصائي أو استشاري', 'Home visit by a specialist or consultant', Icons.local_hospital, imagePath: 'assets/images/services/followup.jpg'),
    ServiceCategory('nursing', 'تمريض منزلي خاص', 'Private home nursing', 'تمريض محترف في البيت، زيارة أو إقامة', 'Professional nursing at home, visits or stays', Icons.medical_services, imagePath: 'assets/images/services/nursing.jpg'),
    ServiceCategory('elderly', 'رعاية المرضى وكبار السن', 'Patient and elderly care', 'خدمات الرعاية التمريضية للمرضى وكبار السن', 'Nursing care for patients and seniors', Icons.elderly, imagePath: 'assets/images/services/elderly.jpg'),
    ServiceCategory('radiology', 'الأشعة', 'Radiology', 'X-ray، سونار، دوبلر، إيكو، رسم قلب', 'X-ray, ultrasound, Doppler, echo, ECG', Icons.radar, imagePath: 'assets/images/services/followup.jpg'),
    ServiceCategory('homeexams', 'الفحوصات المنزلية', 'Home examinations', 'سونار، رسم قلب، إيكو في المنزل', 'Ultrasound, ECG and echo at home', Icons.home_work, imagePath: 'assets/images/services/followup.jpg'),
    ServiceCategory('lab', 'المعمل والتحاليل', 'Lab and tests', 'سحب تحاليل وعينات من المنزل', 'Lab tests and samples collected at home', Icons.science, imagePath: 'assets/images/services/wounds.jpg'),
    ServiceCategory('physio', 'العلاج الطبيعي', 'Physiotherapy', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and mobility rehabilitation sessions', Icons.accessibility_new, imagePath: 'assets/images/services/vitals.jpg'),
    ServiceCategory('equipment', 'الأجهزة الطبية', 'Medical equipment', 'شراء أو تأجير الأجهزة الطبية', 'Buy or rent medical equipment', Icons.monitor_heart, imagePath: 'assets/images/services/elderly.jpg'),
  ];

  static const servicesSeed = <ServiceItem>[
    ServiceItem('n1', 'nursing', 'الحقن والمحاليل', 'Injections and IV fluids', 'تركيب كانيولا، محلول وريدي، حقن عضلي ووريدي، اختبار حساسية', 'Cannula placement, IV fluids, intramuscular and intravenous injections, allergy tests', 'assets/images/services/vitals.jpg'),
    ServiceItem('n2', 'nursing', 'الجروح والغرز', 'Wounds and stitches', 'غيار، فك غرز، غيارات القدم السكري، تنظيف بجهاز الفاكيوم', 'Dressings, stitch removal, diabetic foot dressings, vacuum-device cleaning', 'assets/images/services/wounds.jpg'),
    ServiceItem('n3', 'nursing', 'تمريض الأطفال', 'Pediatric nursing', 'تشفيط البلغم، تنظيف الأنف', 'Phlegm suction, nasal cleaning', 'assets/images/services/nursing.jpg'),
    ServiceItem('n4', 'nursing', 'تركيب القسطرة البولية', 'Urinary catheter placement', 'تحت إشراف طبيب متخصص', 'Under the supervision of a specialist doctor', 'assets/images/services/followup.jpg'),
    ServiceItem('n5', 'nursing', 'خدمات تمريضية أخرى', 'Other nursing services', 'تشفيط، تغيير أنبوبة التغذية، جلسة نيبوليزر، جلسة أكسجين، مساج ليمفاوي', 'Suction, feeding tube change, nebulizer session, oxygen session, lymphatic massage', 'assets/images/services/elderly.jpg'),
    ServiceItem('g1', 'gp', 'كشف منزلي', 'Home visit', 'طلب كشف منزلي بطبيب ممارس عام', 'Request a home visit by a general practitioner', 'assets/images/services/vitals.jpg'),
    ServiceItem('el1', 'elderly', 'الرعاية التمريضية للمرضى وكبار السن', 'Nursing care for patients and seniors', 'رعاية تمريضية للمرضى وكبار السن في البيت', 'Nursing care for patients and seniors at home', 'assets/images/services/elderly.jpg'),
    ServiceItem('l1', 'lab', 'سحب تحاليل وعينات من المنزل', 'Home lab sampling', 'سحب التحاليل والعينات من المنزل', 'Lab tests and samples collected at home', 'assets/images/services/wounds.jpg'),
    ServiceItem('p1', 'physio', 'جلسات علاج طبيعي وتأهيل حركي', 'Physiotherapy and rehab sessions', 'جلسات علاج طبيعي وتأهيل حركي في البيت', 'Physiotherapy and mobility rehab sessions at home', 'assets/images/services/vitals.jpg'),
    ServiceItem('s1', 'specialists', 'باطنة عامة', 'General internal medicine', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/nursing.jpg'),
    ServiceItem('s2', 'specialists', 'جراحة عامة', 'General surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/elderly.jpg'),
    ServiceItem('s3', 'specialists', 'نساء وتوليد', 'Obstetrics and gynecology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/vitals.jpg'),
    ServiceItem('s4', 'specialists', 'أطفال', 'Pediatrics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/wounds.jpg'),
    ServiceItem('s5', 'specialists', 'عظام', 'Orthopedics', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/followup.jpg'),
    ServiceItem('s6', 'specialists', 'القلب والأوعية الدموية', 'Cardiology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/nursing.jpg'),
    ServiceItem('s7', 'specialists', 'صدر', 'Chest', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/elderly.jpg'),
    ServiceItem('s8', 'specialists', 'جراحة مخ وأعصاب', 'Neurosurgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/vitals.jpg'),
    ServiceItem('s9', 'specialists', 'جراحة المسالك البولية', 'Urology surgery', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/wounds.jpg'),
    ServiceItem('s10', 'specialists', 'جلدية', 'Dermatology', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/followup.jpg'),
    ServiceItem('s11', 'specialists', 'أنف وأذن وحنجرة', 'Ear, nose and throat', 'طلب كشف منزلي', 'Request a home visit', 'assets/images/services/nursing.jpg'),
    ServiceItem('r1', 'radiology', 'X-ray', 'X-ray', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/services/nursing.jpg'),
    ServiceItem('r2', 'radiology', 'سونار', 'Ultrasound', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/services/elderly.jpg'),
    ServiceItem('r3', 'radiology', 'دوبلر', 'Doppler', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/services/vitals.jpg'),
    ServiceItem('r4', 'radiology', 'إيكو', 'Echo', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/services/wounds.jpg'),
    ServiceItem('r5', 'radiology', 'رسم قلب', 'ECG', 'طلب الخدمة في المنزل', 'Request this service at home', 'assets/images/services/followup.jpg'),
    ServiceItem('x1', 'homeexams', 'سونار منزلي', 'Home ultrasound', 'طلب الفحص في المنزل', 'Request this exam at home', 'assets/images/services/vitals.jpg'),
    ServiceItem('x2', 'homeexams', 'رسم قلب منزلي', 'Home ECG', 'طلب الفحص في المنزل', 'Request this exam at home', 'assets/images/services/elderly.jpg'),
    ServiceItem('x3', 'homeexams', 'إيكو منزلي', 'Home echo', 'طلب الفحص في المنزل', 'Request this exam at home', 'assets/images/services/nursing.jpg'),
    ServiceItem('q1', 'equipment', 'شراء', 'Buy', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/services/elderly.jpg'),
    ServiceItem('q2', 'equipment', 'تأجير', 'Rent', 'الأصناف والأسعار تُضاف قريبًا', 'Items and prices coming soon', 'assets/images/services/followup.jpg'),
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
  @override
  Future<List<ServiceItem>> servicesFor(String categoryId) async =>
      servicesSeed.where((s) => s.categoryId == categoryId).toList();
  @override
  Future<ServiceItem> service(String id) async => servicesSeed.firstWhere((s) => s.id == id);
  @override
  Future<List<ServiceRequest>> myRequests() async => requestsSeed;
  @override
  Future<ServiceRequest> request(String id) async => requestsSeed.firstWhere((r) => r.id == id);
  @override
  Future<String> submitRequest(Map<String, String> fields) async => 'new-request-id';
  @override
  Future<void> respondToQuote(String requestId, bool accept) async {}
  @override
  Future<String> requestLoginCode(String phone) async => '1234';
  @override
  Future<bool> verifyLoginCode(String phone, String code) async => true;
}
