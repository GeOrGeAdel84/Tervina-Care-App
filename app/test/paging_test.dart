import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/screens/flow.dart';
import 'package:tervena_care/widgets/skeleton.dart';

class _Many extends MockCareRepository {
  final calls = <int>[];
  final int total;
  _Many(this.total);
  @override
  Future<List<ServiceRequest>> myRequests({int offset = 0, int limit = 20}) async {
    calls.add(offset);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return [
      for (var i = offset; i < offset + limit && i < total; i++)
        ServiceRequest(id: 'A-$i', serviceNameAr: 'خدمة $i', serviceNameEn: 'Svc $i', patientName: 'x', phone: '0', address: 'a',
            status: RequestStatus.review, createdLabel: '2026-12-01'),
    ];
  }
}

void main() {
  testWidgets('my orders: skeleton first, then 20 per page, next page when scrolled near the end', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 800));
    final repo = _Many(45);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: MyRequestsScreen(repo: repo))));
    expect(find.byType(SkeletonList), findsOneWidget);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump();
    expect(find.byType(SkeletonList), findsNothing);
    expect(repo.calls, [0]);
    expect(find.text('خدمة 0'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -5000));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump();
    expect(repo.calls, [0, 20]);
    await t.drag(find.byType(ListView), const Offset(0, -9000));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump();
    expect(repo.calls, [0, 20, 40]);
    await t.drag(find.byType(ListView), const Offset(0, -9000));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump();
    expect(repo.calls.length, 3, reason: 'last page had 5 items, so no more requests');
    expect(find.text('خدمة 44'), findsOneWidget);
    await t.binding.setSurfaceSize(null);
  });
}
