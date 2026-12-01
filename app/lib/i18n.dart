import 'package:flutter/material.dart';

/// Tiny bilingual layer (Arabic default, English optional).
/// Swap for a full l10n package in a later phase; keys stay the same.
class I18n extends ChangeNotifier {
  Locale locale = const Locale('ar');
  ThemeMode themeMode = ThemeMode.system;

  bool get isAr => locale.languageCode == 'ar';
  TextDirection get dir => isAr ? TextDirection.rtl : TextDirection.ltr;

  void setLocale(String code) {
    locale = Locale(code);
    notifyListeners();
  }

  void setDark(bool dark) {
    themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    notifyListeners();
  }

  bool get isDark => themeMode == ThemeMode.dark;

  String t(String key) {
    final row = _s[key];
    if (row == null) return key;
    return isAr ? row[0] : row[1];
  }
}

final i18n = I18n();

/// [ar, en]
const Map<String, List<String>> _s = {
  'app_tagline': ['رعاية صحية متكاملة وتمريض منزلي خاص', 'Integrated healthcare and private home nursing'],
  'home': ['الرئيسية', 'Home'],
  'my_requests': ['طلباتي', 'My requests'],
  'more': ['المزيد', 'More'],
  'search_hint': ['ابحث عن خدمة…', 'Search for a service…'],
  'emergency': ['طوارئ', 'Emergency'],
  'online_doctor': ['دكتور أونلاين', 'Online doctor'],
  'our_services': ['خدماتنا', 'Our services'],
  'order_now': ['اطلب الخدمة', 'Request this service'],
  'starting_from': ['السعر بعد التقييم', 'Price after assessment'],
  'request_service': ['طلب خدمة', 'Service request'],
  'patient_name': ['اسم المريض', 'Patient name'],
  'phone_number': ['رقم الموبايل', 'Mobile number'],
  'address': ['العنوان بالتفصيل', 'Detailed address'],
  'set_location': ['تحديد الموقع على الخريطة', 'Set location on the map'],
  'location_set': ['تم تحديد الموقع', 'Location set'],
  'landmark': ['علامة مميزة', 'Nearby landmark'],
  'symptoms': ['الأعراض أو الحالة', 'Symptoms or condition'],
  'notes': ['ملاحظات إضافية', 'Extra notes'],
  'attach_photos': ['أرفق روشتة أو تحاليل', 'Attach prescription or test photos'],
  'send_request': ['إرسال الطلب', 'Send request'],
  'request_sent': ['وصلنا طلبك، وهنراجعه ونبعتلك السعر والميعاد', 'Request received. We will review it and send you the price and appointment'],
  'login_title': ['تسجيل الدخول', 'Sign in'],
  'login_subtitle': ['ادخل رقم موبايلك وهنبعتلك كود', 'Enter your mobile number and we will send you a code'],
  'send_code': ['ابعت الكود', 'Send code'],
  'enter_code': ['كود التحقق', 'Verification code'],
  'sign_in': ['دخول', 'Sign in'],
  'continue_guest': ['الدخول كزائر', 'Continue as guest'],
  'guest_note': ['تقدر تتصفح الخدمات من غير حساب', 'You can browse services without an account'],
  'status_review': ['قيد المراجعة', 'Under review'],
  'status_quoted': ['بانتظار موافقتك', 'Waiting for your approval'],
  'status_accepted': ['مقبول', 'Accepted'],
  'status_done': ['مكتمل', 'Completed'],
  'status_declined': ['مرفوض', 'Declined'],
  'your_price': ['السعر', 'Price'],
  'visit_time': ['ميعاد الزيارة', 'Visit appointment'],
  'accept': ['موافق', 'Accept'],
  'decline': ['رفض', 'Decline'],
  'pay_note': ['الدفع كاش عند الزيارة أو أونلاين', 'Pay cash at the visit or online'],
  'language': ['اللغة', 'Language'],
  'dark_mode': ['الوضع الداكن', 'Dark mode'],
  'about_us': ['من نحن', 'About us'],
  'contact_us': ['تواصل معنا', 'Contact us'],
  'faq': ['الأسئلة الشائعة', 'FAQ'],
  'privacy': ['سياسة الخصوصية', 'Privacy policy'],
  'coverage': ['مناطق التغطية', 'Coverage area'],
  'call': ['اتصال', 'Call'],
  'whatsapp': ['واتساب', 'WhatsApp'],
  'safety_line': [
    'التطبيق بينظم طلبات الخدمات الطبية ولا يقدم تشخيصًا آليًا. الرعاية يقدمها أطباء وتمريض. في الحالات المهددة للحياة اتصل بالإسعاف على ١٢٣ فورًا.',
    'This app organises medical service requests and gives no automated diagnosis. Care is provided by doctors and nursing staff. In a life-threatening situation call 123 immediately.'
  ],
  'empty_requests': ['لسه مفيش طلبات', 'No requests yet'],
  'about_body': [
    'دار تمريض ورعاية صحية منزلية في الزيتون. بنوصلك التمريض والرعاية لحد بيتك، وبتحسب حسابك على السعر والميعاد قبل ما نوافق.',
    'A home nursing and healthcare house in El-Zeitoun. We bring nursing and care to your door, with a clear price and appointment before you agree.'
  ],
  'mock_banner': ['اطلب ممرض أو رعاية لحد بيتك', 'Request a nurse or care at your door'],
  'photos_added': ['صورة مرفوعة', 'photo attached'],
};
