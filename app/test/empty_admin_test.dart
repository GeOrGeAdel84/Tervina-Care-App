import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/screens/admin.dart';

void main() {
  testWidgets('admin stats and board render with zero orders (fresh real database)', (tester) async {
    final saved = List<AdminOrder>.from(mockOrders);
    mockOrders.clear();
    addTearDown(() => mockOrders.addAll(saved));
    await tester.pumpWidget(const MaterialApp(home: AdminStatsScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
