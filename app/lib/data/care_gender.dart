import 'package:flutter/foundation.dart';

/// Care-team services (the server rule is: category parent is "careteam").
/// Ordering any of them needs the caregiver gender: 'male' or 'female'.
const careServiceIds = {'n1', 'n2', 'n3', 'n4', 'n5', 'cc1', 'ca1', 'ci1'};
bool isCareService(String id) => careServiceIds.contains(id);

/// The choice made when the customer entered a care type. The order form starts from it.
final ValueNotifier<String?> careGender = ValueNotifier<String?>(null);

String careGenderLabel(String g, bool ar) =>
    g == 'male' ? (ar ? 'ذكر' : 'Male') : g == 'female' ? (ar ? 'أنثى' : 'Female') : '';
