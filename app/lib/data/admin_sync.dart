import 'package:flutter/material.dart';
import '../screens/admin.dart';
import 'api_client.dart';
import 'attachments.dart';
import 'staff.dart';

/// Glue between the admin screens (which work on in-memory lists) and the backend.
/// In mock mode none of this is called.

AdminOrder orderFromJson(Map j) {
  final status = j['status'] as String;
  final stage = switch (status) {
    'confirmed' => Stage.confirmed,
    'on_way' => Stage.onWay,
    'done' => Stage.done,
    _ => Stage.fresh, // new, quoted, declined, cancelled
  };
  final symptoms = (j['symptoms'] ?? '') as String;
  final notes = (j['notes'] ?? '') as String;
  final cg = (j['caregiver_gender'] ?? '') as String;
  final cgText = cg == 'male' ? 'مقدم الرعاية: ذكر' : cg == 'female' ? 'مقدم الرعاية: أنثى' : '';
  final pg = (j['patient_gender'] ?? '') as String;
  final pgText = pg == 'male' ? 'المريض: ذكر' : pg == 'female' ? 'المريض: أنثى' : '';
  final note = [pgText, cgText, symptoms, notes].where((s) => s.trim().isNotEmpty).join(' - ');
  final when = (j['preferred_time'] ?? '') as String;
  final address = (j['address'] ?? '') as String;
  final refund = switch (j['refund_state']) {
    'requested' => RefundState.requested,
    'refunded' => RefundState.refunded,
    _ => RefundState.none,
  };
  final o = AdminOrder(
    j['id'] as String,
    j['service_name_ar'] as String,
    j['service_name_en'] as String,
    j['patient_name'] as String,
    j['phone'] as String,
    address, address,
    when, when,
    note, note,
    stage,
    (j['price'] as num?)?.toDouble(),
    j['paid_online'] == true,
    status == 'cancelled' || status == 'declined',
    refund,
    (j['refund_amount'] as num?)?.toDouble(),
    j['refund_reason'] as String?,
  );
  o.mapAddress = j['map_address'] as String?;
  o.mapAddressSource = j['map_address_source'] as String?;
  o.defaultPrice = (j['service_default_price'] as num?)?.toDouble();
  o.visitTime = (j['visit_time'] ?? '') as String;
  o.floor = (j['floor'] ?? '') as String;
  o.apartment = (j['apartment'] ?? '') as String;
  o.lat = (j['lat'] as num?)?.toDouble();
  o.lng = (j['lng'] as num?)?.toDouble();
  o.files = [for (final f in (j['files'] as List? ?? const [])) AttachmentInfo.fromJson(f as Map)];
  o.created = ((j['created_at'] ?? '') as String).split('T').first;
  o.cancelReason = (j['cancel_reason'] as String?) ?? (status == 'declined' ? 'العميل رفض السعر' : null);
  o.cancelledBy = (j['cancelled_by'] as String?) ?? '';
  return o;
}

StaffUser staffFromJson(Map j) {
  final perms = <Perm>{};
  for (final p in (j['permissions'] as List? ?? const [])) {
    final perm = permFromKey(p as String);
    if (perm != null) perms.add(perm);
  }
  return StaffUser(
    id: j['id'] as int?,
    name: j['name'] as String,
    username: j['username'] as String,
    password: '',
    female: j['female'] == true,
    isSuper: j['is_super'] == true,
    active: j['active'] != false,
    mustChangePassword: j['must_change_password'] == true,
    perms: perms,
  );
}

/// Orders come 20 at a time, newest first. [adminOrdersHasMore] says another page may exist.
const adminPageSize = 20;
bool adminOrdersHasMore = false;
int _adminOffset = 0;

Future<void> loadAdminOrders() async {
  final list = await api.get('/api/admin/requests', {'limit': '$adminPageSize'}) as List;
  mockOrders
    ..clear()
    ..addAll(list.map((e) => orderFromJson(e as Map)));
  _adminOffset = list.length;
  adminOrdersHasMore = list.length == adminPageSize;
}

/// Appends the next page (skips orders already loaded, in case new ones arrived meanwhile).
Future<void> loadMoreAdminOrders() async {
  if (!adminOrdersHasMore) return;
  final list = await api.get('/api/admin/requests', {'limit': '$adminPageSize', 'offset': '$_adminOffset'}) as List;
  final known = mockOrders.map((o) => o.id).toSet();
  mockOrders.addAll(list.map((e) => orderFromJson(e as Map)).where((o) => !known.contains(o.id)));
  _adminOffset += list.length;
  adminOrdersHasMore = list.length == adminPageSize;
}

/// One order by reference, even when it is on a page that is not loaded yet (used by notifications).
Future<AdminOrder?> fetchAdminOrder(String ref) async {
  final i = mockOrders.indexWhere((o) => o.id == ref);
  if (i >= 0) return mockOrders[i];
  try {
    final o = orderFromJson(await api.get('/api/admin/requests/$ref') as Map);
    mockOrders.add(o);
    return o;
  } catch (_) {
    return null;
  }
}

Future<void> loadStaffUsers() async {
  final list = await api.get('/api/admin/staff') as List;
  staffUsers
    ..clear()
    ..addAll(list.map((e) => staffFromJson(e as Map)));
}

void clearAdminData() {
  mockOrders.clear();
  staffUsers.clear();
  adminOrdersHasMore = false;
  _adminOffset = 0;
}

String _stageKey(Stage s) => switch (s) {
      Stage.confirmed => 'confirmed',
      Stage.onWay => 'on_way',
      Stage.done => 'done',
      Stage.fresh => 'new',
    };

Future<void> apiSetStage(AdminOrder o, Stage s, {double? price, bool? paidOnline, String? visitTime}) =>
    api.post('/api/admin/requests/${o.id}/status', {
      'status': _stageKey(s),
      if (price != null && price > 0) 'price': price,
      if (paidOnline != null) 'paid_online': paidOnline,
      if (visitTime != null && visitTime.isNotEmpty) 'visit_time': visitTime,
    });

Future<void> apiSetVisitTime(AdminOrder o, String v) =>
    api.post('/api/admin/requests/${o.id}/visit-time', {'visit_time': v});

Future<void> apiCancel(AdminOrder o, String reason) =>
    api.post('/api/admin/requests/${o.id}/cancel', {'reason': reason});

Future<void> apiRefund(AdminOrder o, {required bool done, required double amount, required String reason}) =>
    api.post('/api/admin/requests/${o.id}/refund', {
      'action': done ? 'refund' : 'request',
      'amount': amount,
      'reason': reason,
    });

Future<void> apiDeleteOrder(AdminOrder o) => api.delete('/api/admin/requests/${o.id}');

/// Returns the authenticator setup link when a new staff user was created, else null.
Future<String?> apiSaveStaff(StaffUser? existing, {required String username, required String name, required String password, required bool female, required bool active, required Set<Perm> perms}) async {
  final keys = perms.map(permKey).toList();
  String? otpUri;
  if (existing == null || existing.id == null) {
    final r = await api.post('/api/admin/staff', {'username': username, 'name': name, 'password': password, 'female': female, 'permissions': keys});
    otpUri = (r is Map ? r['otp_provisioning_uri'] : null) as String?;
  } else {
    await api.patch('/api/admin/staff/${existing.id}', {
      'name': name,
      'female': female,
      'active': active,
      'permissions': keys,
      if (password.isNotEmpty) 'password': password,
    });
  }
  await loadStaffUsers();
  return otpUri;
}

/// New authenticator secret for a staff user; returns the setup link to show as a QR code.
Future<String> apiResetStaffOtp(int staffId) async {
  final r = await api.post('/api/admin/staff/$staffId/otp/reset');
  return ((r as Map)['otp_provisioning_uri'] ?? '') as String;
}

Future<void> apiDeleteStaff(StaffUser u) async {
  await api.delete('/api/admin/staff/${u.id}');
  await loadStaffUsers();
}

void showApiError(BuildContext context, Object e) {
  final msg = e is ApiException ? e.message : e.toString();
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
