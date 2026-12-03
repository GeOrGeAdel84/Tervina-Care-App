import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/brand.dart';
import '../i18n.dart';
import 'home_button.dart';

/// Shows the authenticator setup as a QR code the admin scans, with the secret as a
/// fallback for anyone who prefers typing it. Shown once, when a staff user is created
/// or their OTP is reset.
class OtpSetupScreen extends StatelessWidget {
  final String uri;
  final String username;
  const OtpSetupScreen({super.key, required this.uri, required this.username});

  String get secret {
    try {
      return Uri.parse(uri).queryParameters['secret'] ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'تفعيل تطبيق المصادقة' : 'Set up the authenticator')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(ar ? 'امسح الكود ده' : 'Scan this code', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.heading(context))),
          const SizedBox(height: 6),
          Text(
              ar
                  ? 'افتح Google Authenticator ودوس + ثم Scan QR code ووجّه الكاميرا للكود. الكود صالح لحساب $username.'
                  : 'Open Google Authenticator, tap + then Scan QR code, and point the camera at it. This code is for $username.',
              style: TextStyle(color: Brand.subtext(context), height: 1.5)),
          const SizedBox(height: 16),
          // Same phone: one tap opens the authenticator app and adds the account, no scanning.
          ElevatedButton.icon(
            key: const ValueKey('addToAuthenticatorButton'),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final ok = await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
                if (!ok) throw Exception('no app handled the link');
              } catch (_) {
                messenger.showSnackBar(SnackBar(
                  content: Text(ar
                      ? 'مفيش تطبيق مصادقة على الموبايل. نزّل Google Authenticator الأول، أو امسح الكود من تحت.'
                      : 'No authenticator app on this phone. Install Google Authenticator first, or scan the code below.'),
                ));
              }
            },
            icon: const Icon(Icons.add_circle_outline, size: 20),
            label: Text(ar ? 'إضافة للـ Authenticator' : 'Add to Authenticator'),
          ),
          const SizedBox(height: 10),
          Center(child: Text(ar ? 'أو امسح الكود من جهاز تاني' : 'Or scan the code from another device',
              style: TextStyle(color: Brand.subtext(context), fontSize: 12.5))),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor)),
              child: QrImageView(data: uri, size: 230, backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 18),
          Text(ar ? 'أو اكتب المفتاح يدويًا' : 'Or type the key manually',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: SelectableText(secret,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
              ),
              IconButton(
                tooltip: ar ? 'نسخ' : 'Copy',
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: secret));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'اتنقل' : 'Copied')));
                },
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(ar ? 'في التطبيق: Enter a setup key ثم Time based.' : 'In the app: Enter a setup key, then Time based.',
              style: TextStyle(color: Brand.subtext(context), fontSize: 12.5)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'تم، المستخدم يضيفه دلوقتي' : 'Done, the user adds it now'),
          ),
          const SizedBox(height: 8),
          Text(ar ? 'الكود ده يظهر مرة واحدة. لو ضاع، اعمل إعادة تعيين OTP من شاشة المستخدمين.' : 'This is shown once. If it is lost, reset the OTP from the users screen.',
              textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context), fontSize: 12)),
        ]),
      ),
    );
  }
}
