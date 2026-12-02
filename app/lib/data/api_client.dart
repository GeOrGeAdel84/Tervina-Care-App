import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);
  @override
  String toString() => message;
}

/// Thin JSON client for the FastAPI backend. Holds the session token in memory.
class ApiClient {
  String baseUrl;
  String? token;
  ApiClient(this.baseUrl);

  Uri _uri(String path, [Map<String, String>? query]) {
    final u = Uri.parse('$baseUrl$path');
    return query == null ? u : u.replace(queryParameters: query);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _run(Future<http.Response> Function() call) async {
    http.Response r;
    try {
      r = await call().timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException(0, 'تعذر الاتصال بالسيرفر / Cannot reach the server');
    }
    final text = utf8.decode(r.bodyBytes);
    dynamic body;
    if (text.isNotEmpty) {
      try {
        body = jsonDecode(text);
      } catch (_) {
        body = text;
      }
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    var msg = 'Error ${r.statusCode}';
    if (body is Map && body['detail'] != null) {
      final d = body['detail'];
      if (d is String) {
        msg = d;
      } else if (d is List && d.isNotEmpty && d.first is Map) {
        final loc = (d.first['loc'] is List) ? (d.first['loc'] as List).last.toString() : '';
        const names = {'address': 'العنوان', 'patient_name': 'اسم المريض', 'phone': 'رقم الموبايل', 'name': 'الاسم', 'password': 'كلمة المرور'};
        final raw = (d.first['msg'] ?? msg).toString().replaceFirst('Value error, ', '');
        msg = names.containsKey(loc) && raw.startsWith('String should have at least')
            ? '${names[loc]} قصير جدًا / ${raw.replaceFirst('String', loc)}'
            : raw;
      }
    }
    throw ApiException(r.statusCode, msg);
  }

  Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _run(() => http.get(_uri(path, query), headers: _headers));
  Future<dynamic> post(String path, [Object? body]) =>
      _run(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));
  Future<dynamic> patch(String path, Object body) =>
      _run(() => http.patch(_uri(path), headers: _headers, body: jsonEncode(body)));
  Future<dynamic> delete(String path) => _run(() => http.delete(_uri(path), headers: _headers));
}

final ApiClient api = ApiClient(apiBaseUrl);
