import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/addresses.dart';
import 'package:tervena_care/screens/addresses.dart';
import 'package:tervena_care/screens/flow.dart';
import 'package:tervena_care/screens/location_map.dart';
import 'package:tervena_care/session.dart';

void main() {
  mapTilesEnabled = false;
  tearDown(() => session.logout());

  testWidgets('form preselects the default saved address; change -> add new shows fields and default checkbox', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    session.loginPatient(fullName: 'عميل', phoneNumber: '01000000000');
    addresses.items = [
      SavedAddress(id: 1, label: 'البيت', address: 'الرحاب', floor: '4', apartment: '41', isDefault: true),
      SavedAddress(id: 2, label: 'الشغل', address: 'التجمع'),
    ];
    await t.pumpWidget(const MaterialApp(home: RequestFormScreen(serviceName: 'x')));
    await t.pumpAndSettle();
    expect(find.text('الرحاب'), findsOneWidget);
    expect(find.byKey(const ValueKey('changeAddress')), findsOneWidget);
    expect(find.byKey(const ValueKey('makeDefault')), findsNothing);
    await t.tap(find.byKey(const ValueKey('changeAddress')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('addr_2')));
    await t.pumpAndSettle();
    expect(find.text('التجمع'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('changeAddress')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('addrAddNew')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('makeDefault')), findsOneWidget);
    expect(find.byKey(const ValueKey('changeAddress')), findsNothing);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('one saved address: no picker, "add another" goes straight to the new address fields', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    session.loginPatient(fullName: 'عميل', phoneNumber: '01000000000');
    addresses.items = [SavedAddress(id: 1, label: 'البيت', address: 'الرحاب', isDefault: true)];
    await t.pumpWidget(const MaterialApp(home: RequestFormScreen(serviceName: 'x')));
    await t.pumpAndSettle();
    expect(find.text('الرحاب'), findsOneWidget);
    expect(find.text('تغيير / عنوان آخر'), findsNothing);
    await t.tap(find.byKey(const ValueKey('changeAddress')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('addrAddNew')), findsNothing); // no picker sheet
    expect(find.byKey(const ValueKey('makeDefault')), findsOneWidget); // new-address fields
    await t.tap(find.text('اختيار عنوان محفوظ'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('changeAddress')), findsOneWidget); // back on the saved one
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('My addresses: lists, adds from the edit screen, deletes', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    session.loginPatient(fullName: 'عميل', phoneNumber: '01000000000');
    addresses.items = [SavedAddress(id: 1, label: 'البيت', address: 'الرحاب', isDefault: true)];
    await t.pumpWidget(const MaterialApp(home: MyAddressesScreen()));
    await t.pumpAndSettle();
    expect(find.text('الرحاب'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('addAddressBtn')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'التجمع الخامس');
    await t.tap(find.text('حفظ'));
    await t.pumpAndSettle();
    expect(addresses.items.length, 2);
    expect(find.text('التجمع الخامس'), findsOneWidget);
    await t.tap(find.byIcon(Icons.delete_outline).first);
    await t.pumpAndSettle();
    await t.tap(find.text('حذف').last);
    await t.pumpAndSettle();
    expect(addresses.items.length, 1);
    await t.binding.setSurfaceSize(null);
  });

  test('mock service: first address becomes default, default moves, delete promotes another', () async {
    session.loginPatient(fullName: 'a', phoneNumber: '01000000000');
    addresses.items = [];
    final a = await addresses.save(SavedAddress(id: 0, address: 'one'));
    expect(a.isDefault, isTrue);
    final b = await addresses.save(SavedAddress(id: 0, address: 'two'), makeDefault: true);
    expect(addresses.defaultAddress!.address, 'two');
    expect(a.isDefault, isFalse);
    await addresses.remove(b);
    expect(addresses.defaultAddress!.address, 'one');
  });
}
