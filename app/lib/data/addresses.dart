import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../session.dart';
import 'api_client.dart';

class SavedAddress {
  int id;
  String label, address, landmark, floor, apartment;
  double? lat, lng;
  bool isDefault;
  SavedAddress({required this.id, this.label = '', required this.address, this.landmark = '', this.floor = '',
      this.apartment = '', this.lat, this.lng, this.isDefault = false});

  factory SavedAddress.fromJson(Map j) => SavedAddress(
        id: j['id'] as int,
        label: (j['label'] ?? '') as String,
        address: (j['address'] ?? '') as String,
        landmark: (j['landmark'] ?? '') as String,
        floor: (j['floor'] ?? '') as String,
        apartment: (j['apartment'] ?? '') as String,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        isDefault: j['is_default'] == true,
      );

  Map<String, dynamic> toJson({bool? makeDefault}) => {
        'label': label, 'address': address, 'landmark': landmark, 'floor': floor, 'apartment': apartment,
        'lat': lat, 'lng': lng, 'is_default': makeDefault ?? isDefault,
      };

  bool sameAs(String a, String lm, String fl, String ap) =>
      address.trim() == a.trim() && landmark.trim() == lm.trim() && floor.trim() == fl.trim() && apartment.trim() == ap.trim();
}

/// The signed-in customer's saved addresses. Real mode: the backend. Mock mode: kept in memory for the demo.
class AddressesService extends ChangeNotifier {
  List<SavedAddress> items = [];
  int _mockId = 1;
  bool loaded = false;

  AddressesService() {
    session.addListener(() {
      if (session.isGuest && (items.isNotEmpty || loaded)) {
        items = [];
        loaded = false;
        notifyListeners();
      }
    });
  }

  SavedAddress? get defaultAddress => items.isEmpty ? null : items.firstWhere((a) => a.isDefault, orElse: () => items.first);

  Future<void> load() async {
    if (useRealApi) {
      if (api.token == null) return;
      final r = await api.get('/api/addresses') as List;
      items = [for (final j in r.cast<Map>()) SavedAddress.fromJson(j)];
    }
    loaded = true;
    notifyListeners();
  }

  void _sort() => items.sort((a, b) => a.isDefault == b.isDefault ? a.id.compareTo(b.id) : (a.isDefault ? -1 : 1));

  Future<SavedAddress> save(SavedAddress a, {bool makeDefault = false}) async {
    final isNew = a.id == 0;
    if (useRealApi) {
      final j = (isNew ? await api.post('/api/addresses', a.toJson(makeDefault: makeDefault)) : await api.patch('/api/addresses/${a.id}', a.toJson(makeDefault: makeDefault || a.isDefault))) as Map;
      await load();
      return items.firstWhere((x) => x.id == j['id']);
    }
    if (isNew) {
      a.id = _mockId++;
      if (items.isEmpty) makeDefault = true;
      items.add(a);
    }
    if (makeDefault) {
      for (final x in items) {
        x.isDefault = x.id == a.id;
      }
    }
    _sort();
    notifyListeners();
    return a;
  }

  Future<void> setDefault(SavedAddress a) async {
    if (useRealApi) {
      await api.post('/api/addresses/${a.id}/default');
      await load();
      return;
    }
    for (final x in items) {
      x.isDefault = x.id == a.id;
    }
    _sort();
    notifyListeners();
  }

  Future<void> remove(SavedAddress a) async {
    if (useRealApi) {
      await api.delete('/api/addresses/${a.id}');
      await load();
      return;
    }
    items.remove(a);
    if (a.isDefault && items.isNotEmpty) items.last.isDefault = true;
    _sort();
    notifyListeners();
  }
}

final AddressesService addresses = AddressesService();
