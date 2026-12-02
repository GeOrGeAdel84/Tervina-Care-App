import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'api_client.dart';

const maxAttachments = 5;
const maxAttachmentMb = 8;
const _allowedExt = ['jpg', 'jpeg', 'png', 'webp', 'pdf'];

/// A file the customer picked, kept in memory until the request is sent.
class PickedAttachment {
  final String name;
  final Uint8List bytes;
  PickedAttachment(this.name, this.bytes);
  bool get isPdf => name.toLowerCase().endsWith('.pdf');
  int get size => bytes.length;
}

/// A file already stored on a real request (admin side).
class AttachmentInfo {
  final int id;
  final String name, mime;
  final int size;
  AttachmentInfo(this.id, this.name, this.mime, this.size);
  factory AttachmentInfo.fromJson(Map j) => AttachmentInfo(j['id'] as int, (j['name'] ?? '') as String, (j['mime'] ?? '') as String, (j['size'] ?? 0) as int);
  bool get isPdf => mime == 'application/pdf';
}

String sizeLabel(int bytes) => bytes >= 1024 * 1024 ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB' : '${(bytes / 1024).ceil()} KB';

class PickResult {
  final List<PickedAttachment> files;
  final List<String> errorsAr, errorsEn;
  PickResult(this.files, this.errorsAr, this.errorsEn);
}

/// Opens the picker (photos and PDF), enforces the limits and returns what is acceptable.
Future<PickResult> pickAttachments(int alreadyPicked) async {
  final ok = <PickedAttachment>[];
  final ar = <String>[], en = <String>[];
  final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _allowedExt);
  for (final f in picked) {
    if (alreadyPicked + ok.length >= maxAttachments) {
      ar.add('الحد الأقصى $maxAttachments ملفات');
      en.add('Maximum $maxAttachments files');
      break;
    }
    final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : '';
    if (!_allowedExt.contains(ext)) {
      ar.add('${f.name}: النوع غير مدعوم (صور أو PDF فقط)');
      en.add('${f.name}: unsupported type (photos or PDF only)');
      continue;
    }
    final bytes = await f.readAsBytes();
    if (bytes.length > maxAttachmentMb * 1024 * 1024) {
      ar.add('${f.name}: أكبر من $maxAttachmentMb ميجا');
      en.add('${f.name}: larger than $maxAttachmentMb MB');
      continue;
    }
    ok.add(PickedAttachment(f.name, bytes));
  }
  return PickResult(ok, ar, en);
}

/// Sends one picked file to a real request. Throws ApiException with the server's message.
Future<void> uploadAttachment(String ref, PickedAttachment f) async {
  http.Response r;
  try {
    r = await http
        .post(Uri.parse('${api.baseUrl}/api/requests/$ref/files').replace(queryParameters: {'name': f.name}),
            headers: {'Content-Type': 'application/octet-stream', if (api.token != null) 'Authorization': 'Bearer ${api.token}'},
            body: f.bytes)
        .timeout(const Duration(seconds: 60));
  } catch (_) {
    throw ApiException(0, 'تعذر رفع الملف / Could not upload the file');
  }
  if (r.statusCode >= 200 && r.statusCode < 300) return;
  var msg = 'Error ${r.statusCode}';
  try {
    final body = r.body;
    final m = RegExp(r'"detail"\s*:\s*"([^"]+)"').firstMatch(body);
    if (m != null) msg = m.group(1)!;
  } catch (_) {}
  throw ApiException(r.statusCode, msg);
}

/// Staff: asks the server for a short-lived link and opens the file (new tab on web).
Future<void> openAttachment(String ref, AttachmentInfo f) async {
  final r = await api.post('/api/admin/requests/$ref/files/${f.id}/link') as Map;
  final ok = await launchUrl(Uri.parse('${api.baseUrl}${r['url']}'), mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication);
  if (!ok) throw ApiException(0, 'تعذر فتح الملف / Could not open the file');
}

Future<void> openInMaps(double lat, double lng) async {
  await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication);
}
