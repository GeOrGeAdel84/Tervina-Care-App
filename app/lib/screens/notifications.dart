import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/admin_sync.dart';
import '../data/notifications.dart';
import '../data/repository.dart';
import '../config/api_config.dart';
import '../i18n.dart';
import '../session.dart';
import 'admin.dart';
import 'flow.dart';
import 'home_button.dart';

/// Bell with an unread counter. Shown on the Home header of customers and staff.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  @override
  void initState() {
    super.initState();
    if (useRealApi && !session.isGuest) {
      notifs.start();
      notifs.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([notifs, session]),
        builder: (context, _) {
          if (session.isGuest) return const SizedBox.shrink();
          final n = notifs.unread;
          return IconButton(
            key: const ValueKey('notifBell'),
            tooltip: i18n.isAr ? 'الإشعارات' : 'Notifications',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
            icon: Badge(
              isLabelVisible: n > 0,
              label: Text(n > 99 ? '99+' : '$n', key: const ValueKey('notifBadge')),
              backgroundColor: const Color(0xFFE53935),
              textColor: Colors.white,
              textStyle: (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1),
              largeSize: 20,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Icon(n > 0 ? Icons.notifications_rounded : Icons.notifications_none_rounded, size: 28, color: Brand.accent(context)),
            ),
          );
        },
      );
}

IconData _icon(String kind) => switch (kind) {
      'new_order' => Icons.assignment_add,
      'confirmed' || 'visit_time' => Icons.event_available,
      'on_way' => Icons.directions_walk,
      'done' => Icons.check_circle_outline,
      'cancelled' || 'quote_declined' => Icons.cancel_outlined,
      'quoted' => Icons.sell_outlined,
      'quote_accepted' => Icons.thumb_up_alt_outlined,
      'refund_requested' || 'refunded' => Icons.undo,
      _ => Icons.notifications_none,
    };

String _ago(DateTime d) {
  final ar = i18n.isAr;
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return ar ? 'الآن' : 'now';
  if (diff.inMinutes < 60) return ar ? 'من ${diff.inMinutes} دقيقة' : '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return ar ? 'من ${diff.inHours} ساعة' : '${diff.inHours} h ago';
  return ar ? 'من ${diff.inDays} يوم' : '${diff.inDays} d ago';
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    notifs.refresh();
  }

  Future<void> _open(NotifItem n) async {
    final ar = i18n.isAr;
    notifs.markRead(n);
    final ref = n.ref;
    if (ref == null) return;
    try {
      if (session.isAdmin) {
        var i = mockOrders.indexWhere((o) => o.id == ref);
        if (i < 0 && useRealApi) {
          await loadAdminOrders();
          i = mockOrders.indexWhere((o) => o.id == ref);
        }
        if (i < 0) throw Exception('missing');
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminOrderScreen(order: mockOrders[i])));
      } else {
        final r = await appRepo.request(ref);
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => RequestDetailScreen(request: r)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'الطلب ده مش متاح دلوقتي' : 'This order is not available')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return ListenableBuilder(
      listenable: notifs,
      builder: (context, _) => Scaffold(
        appBar: TAppBar(
          title: Text(ar ? 'الإشعارات' : 'Notifications'),
          actions: [
            if (notifs.unread > 0)
              TextButton(key: const ValueKey('notifReadAll'), onPressed: notifs.markAll, child: Text(ar ? 'قراءة الكل' : 'Mark all read')),
          ],
        ),
        body: notifs.items.isEmpty
            ? Center(child: Text(ar ? 'مفيش إشعارات' : 'No notifications', style: TextStyle(color: Brand.subtext(context))))
            : RefreshIndicator(
                onRefresh: notifs.refresh,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: notifs.items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = notifs.items[i];
                    return ListTile(
                      key: ValueKey('notif_${n.id}'),
                      onTap: () => _open(n),
                      tileColor: n.read ? null : Brand.accent(context).withValues(alpha: .08),
                      leading: CircleAvatar(
                        backgroundColor: Brand.accent(context).withValues(alpha: .15),
                        child: Icon(_icon(n.kind), color: Brand.accent(context)),
                      ),
                      title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800)),
                      subtitle: Text([if (n.body.isNotEmpty) n.body, _ago(n.created)].join('\n')),
                      isThreeLine: n.body.isNotEmpty,
                      trailing: n.read ? null : Container(width: 10, height: 10, decoration: BoxDecoration(color: Brand.accent(context), shape: BoxShape.circle)),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
