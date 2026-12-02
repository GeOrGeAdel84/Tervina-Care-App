import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/screens/flow.dart';

ServiceRequest r(String stage, {String refund = 'none', String reason = ''}) => ServiceRequest(
    id: 'A-1', serviceNameAr: 'خدمة', serviceNameEn: 'Svc', patientName: 'x', phone: '0', address: 'a',
    status: RequestStatus.review, createdLabel: '', stage: stage, refundState: refund, cancelReason: reason);

Future<void> show(WidgetTester t, ServiceRequest q) async {
  await t.pumpWidget(MaterialApp(home: Scaffold(body: OrderTracker(request: q))));
}

void main() {
  testWidgets('tracker shows the stage note for each status', (t) async {
    i18n.setLocale('ar');
    for (final e in {
      'new': 'استلمنا', 'quoted': 'عرض سعر', 'confirmed': 'تم تأكيد', 'on_way': 'في الطريق ليك', 'done': 'تم إنهاء', 'declined': 'رفض العرض', 'cancelled': 'تم إلغاء'
    }.entries) {
      await show(t, r(e.key));
      expect((t.widget(find.byKey(const ValueKey('trackerNote'))) as Text).data, contains(e.value), reason: e.key);
    }
    await show(t, r('cancelled', reason: 'لا يوجد ممرض'));
    expect(find.textContaining('لا يوجد ممرض'), findsOneWidget);
    await show(t, r('done', refund: 'refunded'));
    expect(find.text('تم رد المبلغ'), findsOneWidget);
    await show(t, r('on_way'));
    expect(find.byIcon(Icons.check), findsNWidgets(3)); // new, confirmed, on the way reached
  });
}
