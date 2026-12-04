import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// One place for "talk to this person": wa.me links and phone calls.
///
/// The number is cleaned to international form first, because wa.me only accepts that:
/// 01221372457 and +20 122 137 2457 both become 201221372457. Anything unparseable returns
/// null, and every caller treats null as "no button", so a missing number degrades quietly.

/// Digits only, in international form, or null when there is nothing usable.
String? intlPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.isEmpty) return null;
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('20')) return d.length >= 11 ? d : null;
  if (d.startsWith('0')) return d.length >= 10 ? '20${d.substring(1)}' : null;
  if (d.length == 10 && d.startsWith('1')) return '20$d';
  return d.length >= 8 ? d : null;
}

/// wa.me link, optionally with a first message typed in.
Uri? waUri(String raw, {String text = ''}) {
  final n = intlPhone(raw);
  if (n == null) return null;
  return Uri.parse(text.isEmpty ? 'https://wa.me/$n' : 'https://wa.me/$n?text=${Uri.encodeComponent(text)}');
}

Uri? telUri(String raw) {
  final n = intlPhone(raw);
  return n == null ? null : Uri.parse('tel:+$n');
}

Future<void> openWa(BuildContext context, String raw, {String text = ''}) async {
  final u = waUri(raw, text: text);
  if (u == null) return;
  if (!await launchUrl(u, mode: LaunchMode.externalApplication) && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(u.toString())));
  }
}

Future<void> openTel(BuildContext context, String raw) async {
  final u = telUri(raw);
  if (u == null) return;
  if (!await launchUrl(u, mode: LaunchMode.externalApplication) && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(u.toString())));
  }
}

/// The green WhatsApp dot, sized to sit next to a phone number. Renders nothing for a bad number.
class WhatsAppButton extends StatelessWidget {
  final String phone;
  final String? text;
  final double size;
  const WhatsAppButton({super.key, required this.phone, this.text, this.size = 20});

  @override
  Widget build(BuildContext context) {
    if (waUri(phone) == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'WhatsApp',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.chat, size: size, color: const Color(0xFF25D366)),
      onPressed: () => openWa(context, phone, text: text ?? ''),
    );
  }
}

/// The phone handset next to a number. Renders nothing for a bad number.
class CallButton extends StatelessWidget {
  final String phone;
  final double size;
  const CallButton({super.key, required this.phone, this.size = 20});

  @override
  Widget build(BuildContext context) {
    if (telUri(phone) == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Call',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.call, size: size, color: const Color(0xFF2E9BDA)),
      onPressed: () => openTel(context, phone),
    );
  }
}
