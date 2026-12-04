import 'package:flutter/foundation.dart';
import 'saved_session.dart';

/// How the home screen shows the services. More styles can be added to the enum later.
enum ServicesLayout { classic, orbit }

/// THE DEFAULT. One line: change it to ServicesLayout.orbit to make Orbit the default for
/// everyone who has not picked a style yet.
const ServicesLayout defaultServicesLayout = ServicesLayout.classic;

const _kKey = 'services_layout';

/// The current choice. The home screen listens to it, so a change shows at once.
final ValueNotifier<ServicesLayout> servicesLayout = ValueNotifier(defaultServicesLayout);

/// Read the saved choice once at start-up. Unknown or missing values keep the default.
Future<void> loadServicesLayout() async {
  final v = await readPref(_kKey);
  for (final l in ServicesLayout.values) {
    if (l.name == v) servicesLayout.value = l;
  }
}

Future<void> chooseServicesLayout(ServicesLayout l) async {
  servicesLayout.value = l;
  await writePref(_kKey, l.name);
}
