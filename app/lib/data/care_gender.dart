import 'package:flutter/foundation.dart';

/// Care-team services (the server rule is: category parent is "careteam").
/// Ordering any of them needs the caregiver gender: 'male' or 'female'.
const careServiceIds = {'n1', 'n2', 'n3', 'n4', 'n5', 'cc1', 'ca1', 'ci1'};
bool isCareService(String id) => careServiceIds.contains(id);

/// Shared care-home rooms (double, triple, quad): the patient's gender is required, same-gender rooms only.
const sharedRoomIds = {'ch2', 'ch3', 'ch4'};
bool isSharedRoom(String id) => sharedRoomIds.contains(id);

/// The choice made when the customer entered a care type. The order form starts from it.
final ValueNotifier<String?> careGender = ValueNotifier<String?>(null);

String careGenderLabel(String g, bool ar) =>
    g == 'male' ? (ar ? 'ذكر' : 'Male') : g == 'female' ? (ar ? 'أنثى' : 'Female') : '';


/// Nursing / care-team shift chosen when the customer enters a care type:
/// '8h', '12h', '24h', or 'visit' (a one-off home visit service).
final ValueNotifier<String?> careShift = ValueNotifier<String?>(null);

/// The home services picked when the shift is 'visit' (service ids, in the order picked).
final ValueNotifier<List<String>> careVisitServices = ValueNotifier<List<String>>(const []);

const careShiftIds = ['8h', '12h', '24h', 'visit'];

String careShiftLabel(String? id, bool ar) => switch (id) {
      '8h' => ar ? '٨ ساعات' : '8 hours',
      '12h' => ar ? '١٢ ساعة' : '12 hours',
      '24h' => ar ? '٢٤ ساعة' : '24 hours',
      'visit' => ar ? 'خدمة زيارة منزلية' : 'Home visit service',
      _ => '',
    };

void clearCareChoices() {
  careGender.value = null;
  careShift.value = null;
  careVisitServices.value = const [];
}
