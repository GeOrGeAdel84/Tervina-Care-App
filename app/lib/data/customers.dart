import '../config/api_config.dart';
import '../screens/admin.dart';
import 'admin_sync.dart';
import 'api_client.dart';

/// A customer is a phone number + name. Money and order counts come from their requests.
class CustomerInfo {
  final int id;
  final String name, phone;
  final String? address, landmark;
  final bool hasLocation;
  final DateTime createdAt;
  final DateTime? lastOrderAt;
  final int orders, done;
  final double spent; // completed orders minus money returned
  final List<AdminOrder> history;
  const CustomerInfo({
    required this.id, required this.name, required this.phone, this.address, this.landmark,
    this.hasLocation = false, required this.createdAt, this.lastOrderAt,
    required this.orders, required this.done, required this.spent, this.history = const [],
  });
  double get average => done == 0 ? 0 : spent / done;
}

CustomerInfo customerFromJson(Map j) => CustomerInfo(
      id: j['id'] as int,
      name: j['name'] as String,
      phone: j['phone'] as String,
      address: j['address'] as String?,
      landmark: j['landmark'] as String?,
      hasLocation: j['lat'] != null && j['lng'] != null,
      createdAt: DateTime.tryParse(j['created_at'] as String) ?? DateTime.now(),
      lastOrderAt: j['last_order_at'] == null ? null : DateTime.tryParse(j['last_order_at'] as String),
      orders: (j['orders'] as num).toInt(),
      done: (j['done'] as num).toInt(),
      spent: (j['total_spent'] as num).toDouble(),
      history: [for (final o in (j['orders_list'] as List? ?? const [])) orderFromJson(o as Map)],
    );

/// Mock mode: customers are derived from the sample orders, grouped by phone.
List<CustomerInfo> _mockCustomers() {
  final byPhone = <String, List<AdminOrder>>{};
  for (final o in mockOrders) {
    byPhone.putIfAbsent(o.phone, () => []).add(o);
  }
  final now = DateTime.now();
  var i = 0;
  final out = <CustomerInfo>[];
  byPhone.forEach((phone, list) {
    final valid = list.where((o) => !o.cancelled).toList();
    final done = valid.where((o) => o.stage == Stage.done).toList();
    final spent = done.fold<double>(0, (a, o) => a + (o.price ?? 0) - (o.refund == RefundState.refunded ? (o.refundAmount ?? 0) : 0));
    out.add(CustomerInfo(
      id: 100 + i, name: list.first.patient, phone: phone, address: list.first.areaAr, landmark: null,
      createdAt: now.subtract(Duration(days: i * 6 + 2)),
      lastOrderAt: valid.isEmpty ? null : now.subtract(Duration(days: i)),
      orders: valid.length, done: done.length, spent: spent, history: list,
    ));
    i++;
  });
  return out;
}

Future<List<CustomerInfo>> loadCustomers() async {
  if (!useRealApi) return _mockCustomers();
  final list = await api.get('/api/admin/customers', {'limit': '2000'}) as List;
  return [for (final j in list.cast<Map>()) customerFromJson(j)];
}

Future<CustomerInfo> loadCustomerDetail(CustomerInfo c) async {
  if (!useRealApi) return c;
  return customerFromJson(await api.get('/api/admin/customers/${c.id}') as Map);
}
