import 'package:flutter/material.dart';

/// معرض البتول للمستلزمات والأجهزة الطبية — the shop's own details.
/// Everything here comes from the shop's poster and the owner's voice note.
/// Change a value here and the whole showroom page follows.
class Batoul {
  static const String nameAr = 'معرض البتول للمستلزمات والأجهزة الطبية';
  static const String nameEn = 'El-Batoul medical supplies and equipment showroom';
  static const String addressAr = '٣٣ شارع سنان - الزيتون';
  static const String addressEn = '33 Sinan St., El-Zeitoun';
  static const String facebookUrl = 'https://www.facebook.com/share/16X3S6D89zT/';
  static const String taglineAr = 'كل ما تحتاجه من مستلزمات طبية';
  static const String taglineEn = 'Everything you need in medical supplies';
  static const String mottoAr = 'اختر البتول راحة واطمئنان';
  static const String mottoEn = 'Choose El-Batoul for comfort and peace of mind';

  /// The shop's four numbers. Each one opens a WhatsApp chat, and can be called.
  /// Order matters: the owner wants 01274947575 shown first, the rest keep their order.
  static const List<String> phones = ['01274947575', '01221372457', '01010463216', '01022599023'];

  static const String deliveryAr = 'التوصيل مجاني في نطاق الزيتون، وفي أسرع وقت';
  static const String deliveryEn = 'Free delivery within El-Zeitoun, as fast as possible';

  static const String posterAsset = 'assets/images/ai/batoul_poster.jpg';
  static const String logoAsset = 'assets/images/ai/batoul_logo.png';

  /// The poster's own colours: teal and gold.
  static const Color teal = Color(0xFF0F6B5C);
  static const Color tealDeep = Color(0xFF0A4A40);
  static const Color gold = Color(0xFFC9A227);
  static const Color cream = Color(0xFFF4F1E6);
}
