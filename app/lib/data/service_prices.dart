import '../config/api_config.dart';
import 'api_client.dart';
import 'repository.dart';

/// A service with its default price (what is prefilled on orders for that service).
class ServicePrice {
  final String id, categoryId, categoryAr, categoryEn, nameAr, nameEn;
  double? price;
  ServicePrice(this.id, this.categoryId, this.categoryAr, this.categoryEn, this.nameAr, this.nameEn, this.price);
}

/// Mock mode keeps prices in memory only.
final Map<String, double> _mockPrices = {'n1': 200, 'd1': 400};

Future<List<ServicePrice>> loadServicePrices() async {
  if (useRealApi) {
    final list = await api.get('/api/admin/services') as List;
    return [
      for (final j in list.cast<Map>())
        ServicePrice(j['id'] as String, j['category_id'] as String, j['category_name_ar'] as String, j['category_name_en'] as String,
            j['name_ar'] as String, j['name_en'] as String, (j['default_price'] as num?)?.toDouble()),
    ];
  }
  final cats = {for (final c in [...MockCareRepository.categoriesSeed, ...MockCareRepository.subcategoriesSeed]) c.id: c};
  return [
    for (final s in MockCareRepository.servicesSeed)
      ServicePrice(s.id, s.categoryId, cats[s.categoryId]?.nameAr ?? '', cats[s.categoryId]?.nameEn ?? '', s.nameAr, s.nameEn, _mockPrices[s.id]),
  ];
}

/// [price] null clears the default. Throws ApiException with the server's message.
Future<void> saveServicePrice(ServicePrice s, double? price) async {
  if (useRealApi) {
    await api.patch('/api/admin/services/${s.id}', {'default_price': price});
  } else if (price == null) {
    _mockPrices.remove(s.id);
  } else {
    _mockPrices[s.id] = price;
  }
  s.price = price;
}
