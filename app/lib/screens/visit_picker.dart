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

/// Earliest allowed visit: one hour from now, rounded up to the next 5 minutes.
DateTime earliestVisit([DateTime? now]) {
  final t = (now ?? DateTime.now()).add(const Duration(hours: 1));
  final up = DateTime(t.year, t.month, t.day, t.hour, t.minute).add(Duration(minutes: (5 - t.minute % 5) % 5));
  return up;
}

/// True when [d] is less than an hour away (or already past).
bool tooSoon(DateTime d, [DateTime? now]) => d.isBefore(earliestVisit(now));

/// Bottom sheet with a calendar and a time wheel. Returns the chosen text, or null if closed.
/// Dates before today and times already passed today are refused.
Future<String?> pickVisitTime(BuildContext context, {DateTime? now}) {
  final ar = i18n.isAr;
  final n = now ?? DateTime.now();
  final min = earliestVisit(n);
  final firstDay = DateTime(min.year, min.month, min.day);
  var d = firstDay;
  var t = DateTime(2000, 1, 1, min.hour, min.minute);
  final minTime = ValueNotifier<DateTime?>(DateTime(2000, 1, 1, min.hour, min.minute));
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
              initialDate: firstDay,
              firstDate: firstDay,
              lastDate: firstDay.add(const Duration(days: 365)),
              onDateChanged: (v) {
                d = v;
                // The one-hour rule only applies on the first allowed day; later days take any time.
                minTime.value = v == firstDay ? DateTime(2000, 1, 1, min.hour, min.minute) : null;
              },
            ),
            _TimeWheel(initial: t, minTime: minTime, onChanged: (v) => t = v),
            const SizedBox(height: 8),
            ElevatedButton(
              key: const ValueKey('visitConfirm'),
              onPressed: () {
                final chosen = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                if (tooSoon(chosen, now)) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text(ar ? 'لازم الميعاد يكون بعد ساعة على الأقل من دلوقتي' : 'The visit must be at least one hour from now')));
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
  final ValueNotifier<DateTime?> minTime;
  const _TimeWheel({required this.initial, required this.onChanged, required this.minTime});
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

  @override
  void initState() {
    super.initState();
    widget.minTime.addListener(_snap);
  }

  @override
  void dispose() {
    widget.minTime.removeListener(_snap);
    super.dispose();
  }

  DateTime get _value => DateTime(2000, 1, 1, (hour12 % 12) + (pm ? 12 : 0), minute);

  /// Moves the wheels to the earliest allowed time when the picked time is too early.
  void _snap() {
    final m = widget.minTime.value;
    if (m == null || !_value.isBefore(m)) return;
    hour12 = m.hour % 12 == 0 ? 12 : m.hour % 12;
    minute = m.minute;
    pm = m.hour >= 12;
    for (final x in [(hc, hour12 - 1), (mc, minute ~/ 5), (pc, pm ? 1 : 0)]) {
      if (x.$1.hasClients) x.$1.animateToItem(x.$2, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    widget.onChanged(_value);
  }

  void _emit() {
    widget.onChanged(_value);
    final m = widget.minTime.value;
    if (m != null && _value.isBefore(m)) Future.delayed(const Duration(milliseconds: 200), () { if (mounted) _snap(); });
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
