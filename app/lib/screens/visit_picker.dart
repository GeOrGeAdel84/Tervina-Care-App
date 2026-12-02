import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../i18n.dart';

const _daysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _daysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "الخميس 3 ديسمبر - 6:00 م"
String formatVisit(DateTime d) {
  final ar = i18n.isAr;
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final p = d.hour < 12 ? (ar ? 'صباحاً' : 'AM') : (ar ? 'مساءً' : 'PM');
  final day = ar ? _daysAr[d.weekday - 1] : _daysEn[d.weekday - 1];
  final mon = ar ? _monthsAr[d.month - 1] : _monthsEn[d.month - 1];
  return '$day ${d.day} $mon - $h:$m $p';
}

/// True when [d] is already in the past (a minute of slack).
bool isPast(DateTime d, [DateTime? now]) => d.isBefore((now ?? DateTime.now()).subtract(const Duration(minutes: 1)));

/// Bottom sheet with a calendar and a time wheel. Returns the chosen text, or null if closed.
/// Dates before today and times already passed today are refused.
Future<String?> pickVisitTime(BuildContext context, {DateTime? now}) {
  final ar = i18n.isAr;
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  var d = today;
  var start = n.add(const Duration(hours: 1));
  var t = DateTime(2000, 1, 1, start.hour, 0);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(ar ? 'اختر ميعاد الزيارة' : 'Choose the visit time', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            CalendarDatePicker(
              key: const ValueKey('visitCalendar'),
              initialDate: today,
              firstDate: today,
              lastDate: today.add(const Duration(days: 365)),
              onDateChanged: (v) => d = v,
            ),
            _TimeWheel(initial: t, onChanged: (v) => t = v),
            const SizedBox(height: 8),
            ElevatedButton(
              key: const ValueKey('visitConfirm'),
              onPressed: () {
                final chosen = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                if (isPast(chosen, now)) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text(ar ? 'الميعاد ده عدّى. اختر وقت جاي.' : 'That time has passed. Choose a time in the future.')));
                  return;
                }
                Navigator.pop(ctx, formatVisit(chosen));
              },
              child: Text(ar ? 'تأكيد' : 'Confirm'),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Read-only field that opens [pickVisitTime]; the text lives in [controller].
class VisitTimeField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final VoidCallback? onChanged;
  final bool clearable;
  const VisitTimeField({super.key, required this.controller, required this.label, this.onChanged, this.clearable = false});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return TextField(
      key: const ValueKey('visitField'),
      controller: controller,
      readOnly: true,
      showCursor: false,
      onTap: () async {
        final v = await pickVisitTime(context);
        if (v != null) {
          controller.text = v;
          onChanged?.call();
        }
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: ar ? 'اضغط لاختيار اليوم والساعة' : 'Tap to choose the day and time',
        prefixIcon: Icon(Icons.edit_calendar, color: Brand.accent(context)),
        suffixIcon: clearable && controller.text.isNotEmpty
            ? IconButton(icon: const Icon(Icons.close), onPressed: () { controller.clear(); onChanged?.call(); })
            : const Icon(Icons.expand_more),
      ),
    );
  }
}

/// 12-hour wheel: hour, minute (every 5), and صباحاً / مساءً.
class _TimeWheel extends StatefulWidget {
  final DateTime initial;
  final ValueChanged<DateTime> onChanged;
  const _TimeWheel({required this.initial, required this.onChanged});
  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  late int hour12 = widget.initial.hour % 12 == 0 ? 12 : widget.initial.hour % 12;
  late int minute = (widget.initial.minute ~/ 5) * 5;
  late bool pm = widget.initial.hour >= 12;
  late final hc = FixedExtentScrollController(initialItem: hour12 - 1);
  late final mc = FixedExtentScrollController(initialItem: minute ~/ 5);
  late final pc = FixedExtentScrollController(initialItem: pm ? 1 : 0);

  void _emit() {
    final h = (hour12 % 12) + (pm ? 12 : 0);
    widget.onChanged(DateTime(2000, 1, 1, h, minute));
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final style = (Theme.of(context).textTheme.titleMedium ?? const TextStyle()).copyWith(fontSize: 22, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface);
    Widget wheel(Key k, FixedExtentScrollController c, List<String> items, ValueChanged<int> f, double w) => SizedBox(
          width: w,
          child: CupertinoPicker(
            key: k,
            scrollController: c,
            itemExtent: 40,
            magnification: 1.1,
            useMagnifier: true,
            selectionOverlay: Container(
              decoration: BoxDecoration(
                border: Border.symmetric(horizontal: BorderSide(color: Brand.medicalBlue.withValues(alpha: .6))),
                color: Brand.medicalBlue.withValues(alpha: .08),
              ),
            ),
            onSelectedItemChanged: (i) {
              f(i);
              _emit();
            },
            children: [for (final x in items) Center(child: Text(x, style: style))],
          ),
        );
    return SizedBox(
      height: 130,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          wheel(const ValueKey('wheelHour'), hc, [for (var i = 1; i <= 12; i++) '$i'], (i) => hour12 = i + 1, 70),
          Text(':', style: style),
          wheel(const ValueKey('wheelMinute'), mc, [for (var i = 0; i < 60; i += 5) i.toString().padLeft(2, '0')], (i) => minute = i * 5, 70),
          const SizedBox(width: 12),
          wheel(const ValueKey('wheelPeriod'), pc, [ar ? 'صباحاً' : 'AM', ar ? 'مساءً' : 'PM'], (i) => pm = i == 1, 100),
        ]),
      ),
    );
  }
}
