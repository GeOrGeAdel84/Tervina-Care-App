import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/session.dart';

void main() {
  testWidgets('setting shellTab to 0 (after sign in) switches the shell to Home', (t) async {
    await t.pumpWidget(MaterialApp(home: MainShell(repo: MockCareRepository())));
    shellTab.value = 2;
    await t.pump();
    expect(find.byType(AppBar), findsOneWidget); // More tab has an app bar, Home does not
    shellTab.value = 0;
    await t.pump();
    expect(find.byType(AppBar), findsNothing);
  });
}
