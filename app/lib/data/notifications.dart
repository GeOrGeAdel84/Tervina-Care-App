import 'dart:async';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../session.dart';
import 'api_client.dart';

class NotifItem {
  final int id;
  final String kind, title, body;
  final String? ref;
  final DateTime created;
  bool read;
  NotifItem(this.id, this.kind, this.ref, this.title, this.body, this.created, this.read);
}

/// In-app notifications (the bell). Real mode: the backend, refreshed every 30 s while the app is open.
/// Mock mode: a few demo items so the screens can be shown.
class NotificationsService extends ChangeNotifier {
  List<NotifItem> items = [];
  Timer? _timer;
  Role _role = Role.guest;

  NotificationsService() {
    session.addListener(_onSession);
    _onSession();
  }

  int get unread => items.where((n) => !n.read).length;
  String get _base => session.isAdmin ? '/api/admin/notifications' : '/api/notifications';

  void _onSession() {
    if (session.role == _role) return;
    _role = session.role;
    items = [];
    if (_role == Role.guest) {
      _timer?.cancel();
      _timer = null;
    } else if (useRealApi) {
      start();
      refresh();
    } else {
      items = _demo(_role == Role.admin);
    }
    notifyListeners();
  }

  /// Starts the 30 s refresh (safe to call many times).
  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  Future<void> refresh() async {
    if (!useRealApi || session.isGuest || api.token == null) return;
    try {
      final r = await api.get(_base, {'limit': '50'}) as Map;
      items = [
        for (final j in (r['items'] as List).cast<Map>())
          NotifItem(j['id'] as int, j['kind'] as String, j['request_ref'] as String?, j['title'] as String,
              (j['body'] ?? '') as String, DateTime.tryParse('${j['created_at']}Z')?.toLocal() ?? DateTime.now(), j['read'] == true),
      ];
      notifyListeners();
    } catch (_) {
      // offline or signed out: keep what we have, try again at the next tick
    }
  }

  Future<void> markRead(NotifItem n) async {
    if (n.read) return;
    n.read = true;
    notifyListeners();
    if (useRealApi) {
      try {
        await api.post('$_base/${n.id}/read');
      } catch (_) {}
    }
  }

  Future<void> markAll() async {
    for (final n in items) {
      n.read = true;
    }
    notifyListeners();
    if (useRealApi) {
      try {
        await api.post('$_base/read-all');
      } catch (_) {}
    }
  }

  static List<NotifItem> _demo(bool admin) {
    final now = DateTime.now();
    return admin
        ? [
            NotifItem(1, 'new_order', 'A-1043', 'طلب جديد A-1043', 'تمريض الأطفال - مريم أحمد', now.subtract(const Duration(minutes: 3)), false),
            NotifItem(2, 'new_order', 'A-1042', 'طلب جديد A-1042', 'الحقن والمحاليل - الحاج محمود', now.subtract(const Duration(minutes: 40)), false),
            NotifItem(3, 'refund_requested', 'A-1038', 'طلب مرتجع A-1038', '400 جنيه', now.subtract(const Duration(hours: 5)), true),
          ]
        : [
            NotifItem(1, 'confirmed', 'A-1042', 'تم تأكيد ميعاد الزيارة A-1042', 'الخميس 3 ديسمبر - 6:00 مساءً', now.subtract(const Duration(minutes: 10)), false),
            NotifItem(2, 'on_way', 'A-1039', 'الممرض في الطريق A-1039', '', now.subtract(const Duration(hours: 2)), true),
          ];
  }
}

final NotificationsService notifs = NotificationsService();
