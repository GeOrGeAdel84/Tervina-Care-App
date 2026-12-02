import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/screens/account.dart';

void main() {
  testWidgets('About us shows the brand and the text', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1400));
    i18n.setLocale('ar');
    await t.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.text('تيرفينا للرعاية الطبية'), findsOneWidget);
    expect(find.textContaining('مفيش مفاجآت'), findsOneWidget);
    expect(find.text('صحتك وراحتك أولويتنا.'), findsOneWidget);
  });
}
