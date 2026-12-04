import 'package:flutter/material.dart';

/// Single source of truth for branding. Change the name, logo or colours
/// here and the whole app follows. Nothing in the UI hardcodes these.
class Brand {
  static const String nameEn = 'Tervena Home Care';
  static const String nameAr = 'تيرفينا للرعاية الطبية';

  static const String taglineAr = 'رعاية صحية متكاملة وتمريض منزلي خاص';
  static const String taglineEn = 'Integrated healthcare and private home nursing';

  static const String phonePrimary = '01022599023';
  static const String phoneSecondary = '01221374657';

  /// The business line the customer-side WhatsApp and call buttons use. One place to change it.
  /// (This is the company number, not a personal one.)
  static const String businessPhone = '+201221372457';
  static const String businessPhoneDisplay = '01221372457';

  static const String addressAr = '١٠ شارع المعسكر، ميدان ابن الحكم، الزيتون';
  static const String addressEn = '10 El-Maaskar St., Ibn El-Hakam Sq., El-Zeitoun, Cairo';

  static const String coverageAr = 'الزيتون والمناطق المجاورة بالقاهرة';
  static const String coverageEn = 'El-Zeitoun and surrounding Cairo areas';

  static const String logoAsset = 'assets/images/logo_mark.png';
  static const String logoAssetGold = 'assets/images/logo_mark_gold.png';
  static const String bannerIconAsset = 'assets/images/banner_icon.png';

  static const Color navy = Color(0xFF082C60);
  static const Color nightNavy = Color(0xFF1E2630);
  static const Color primary = Color(0xFF02439D);
  static const Color medicalBlue = Color(0xFF2D9CDB);
  static const Color heartRed = Color(0xFFE63946);
  static const Color softBlue = Color(0xFFEAF4FF);

  /// Heading text colour: brand blue in light mode, white in dark mode.
  /// Brand blue that stays readable on dark backgrounds (icons, text, outlined buttons).
  static Color accent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8CC4FF) : primary;
  static Color accentNavy(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? const Color(0xFFBFD7FF) : navy;

  /// Dark brand blues become light on a dark theme; other colors are unchanged.
  static Color lift(BuildContext context, Color c) =>
      Theme.of(context).brightness == Brightness.dark && (c == primary || c == navy) ? const Color(0xFF8CC4FF) : c;

  static Color heading(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Colors.white : primary;

  /// Secondary text colour: readable in both modes.
  static Color subtext(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade400 : Colors.grey.shade600;
}
