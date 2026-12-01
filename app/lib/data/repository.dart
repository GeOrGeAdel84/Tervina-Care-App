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
    ServiceCategory('nursing', 'تمريض منزلي خاص', 'Private home nursing', 'تمريض محترف في البيت، زيارة أو إقامة', 'Professional nursing at home, visits or stays', Icons.medical_services, imagePath: 'assets/images/services/nursing.jpg'),
    ServiceCategory('elderly', 'رعاية كبار السن', 'Elderly care', 'مرافقة ورعاية يومية لكبار السن', 'Daily companionship and care for seniors', Icons.elderly, imagePath: 'assets/images/services/elderly.jpg'),
    ServiceCategory('followup', 'متابعة الحالات المرضية', 'Case follow-up', 'متابعة دورية للحالات المزمنة وبعد العمليات', 'Regular follow-up for chronic and post-op cases', Icons.monitor_heart, imagePath: 'assets/images/services/followup.jpg'),
    ServiceCategory('wounds', 'العناية بالجروح والقرح', 'Wound & ulcer care', 'تغيير على الجروح وقرح الفراش بأيدي متخصصة', 'Specialised wound and bedsore dressing', Icons.healing, imagePath: 'assets/images/services/wounds.jpg'),
    ServiceCategory('vitals', 'قياس العلامات الحيوية', 'Vital signs & care', 'قياس الضغط والسكر والعلامات وتقديم الرعاية اللازمة', 'Vitals measurement and the needed care', Icons.favorite, imagePath: 'assets/images/services/vitals.jpg'),
  ];

  static const servicesSeed = <ServiceItem>[
    ServiceItem('n1', 'nursing', 'الحقن والمحاليل', 'Injections and IV fluids', 'تركيب كانيولا، محلول وريدي، حقن عضلي ووريدي، اختبار حساسية', 'Cannula placement, IV fluids, intramuscular and intravenous injections, allergy tests', 'assets/images/services/vitals.jpg'),
    ServiceItem('n2', 'nursing', 'الجروح والغرز', 'Wounds and stitches', 'غيار، فك غرز، غيارات القدم السكري، تنظيف بجهاز الفاكيوم', 'Dressings, stitch removal, diabetic foot dressings, vacuum-device cleaning', 'assets/images/services/wounds.jpg'),
    ServiceItem('n3', 'nursing', 'تمريض الأطفال', 'Pediatric nursing', 'تشفيط البلغم، تنظيف الأنف', 'Phlegm suction, nasal cleaning', 'assets/images/services/nursing.jpg'),
    ServiceItem('n4', 'nursing', 'تركيب القسطرة البولية', 'Urinary catheter placement', 'تحت إشراف طبيب متخصص', 'Under the supervision of a specialist doctor', 'assets/images/services/followup.jpg'),
    ServiceItem('n5', 'nursing', 'خدمات تمريضية أخرى', 'Other nursing services', 'تشفيط، تغيير أنبوبة التغذية، جلسة نيبوليزر، جلسة أكسجين، مساج ليمفاوي', 'Suction, feeding tube change, nebulizer session, oxygen session, lymphatic massage', 'assets/images/services/elderly.jpg'),
    ServiceItem('e1', 'elderly', 'رعاية يومية لمسن', 'Daily elderly care', 'مساعدة في النظافة والأكل والحركة', 'Help with hygiene, meals and movement'),
    ServiceItem('e2', 'elderly', 'مرافقة مسن خارج البيت', 'Elderly escort', 'مرافقة للكشف أو المشاوير', 'Escort to appointments and errands'),
    ServiceItem('f1', 'followup', 'متابعة أسبوعية', 'Weekly follow-up', 'زيارة متابعة وتسجيل تطور الحالة', 'A follow-up visit with progress notes'),
    ServiceItem('w1', 'wounds', 'تغيير على جرح', 'Wound dressing', 'تعقيم وتغيير بخامات معقمة', 'Sterile dressing change'),
    ServiceItem('w2', 'wounds', 'عناية بقرح الفراش', 'Bedsore care', 'خطة عناية ومتابعة لقرح الفراش', 'A care plan and follow-up for bedsores'),
    ServiceItem('v1', 'vitals', 'قياس علامات حيوية', 'Vital signs check', 'ضغط، سكر، حرارة، نبض وتشبع أكسجين', 'Pressure, sugar, temperature, pulse, SpO2'),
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
