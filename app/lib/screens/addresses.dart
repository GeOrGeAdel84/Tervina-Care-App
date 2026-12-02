import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/addresses.dart';
import '../data/api_client.dart';
import '../data/location.dart';
import '../i18n.dart';
import 'home_button.dart';
import 'location_map.dart';

const addressLabels = ['البيت', 'الشغل'];

/// Full details of a saved address: label, text, landmark, floor, apartment and a small map.
class AddressCard extends StatelessWidget {
  final SavedAddress a;
  final bool selected;
  final double mapHeight;
  final Widget? trailing;
  const AddressCard({super.key, required this.a, this.selected = false, this.mapHeight = 120, this.trailing});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final sub = TextStyle(fontSize: 12.5, color: Brand.subtext(context));
    final details = [
      if (a.floor.isNotEmpty) '${ar ? 'الدور' : 'Floor'} ${a.floor}',
      if (a.apartment.isNotEmpty) '${ar ? 'شقة' : 'Apt'} ${a.apartment}',
    ].join(' - ');
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? Brand.accent(context) : Brand.subtext(context).withValues(alpha: .25), width: selected ? 2 : 1),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(a.label == 'الشغل' ? Icons.work_rounded : Icons.home_rounded, color: Brand.accent(context), size: 20),
          const SizedBox(width: 6),
          Expanded(child: Text(a.label.isEmpty ? (ar ? 'عنوان' : 'Address') : a.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          if (a.isDefault)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Brand.accent(context).withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
              child: Text(ar ? 'الافتراضي' : 'Default', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Brand.accent(context))),
            ),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: 6),
        Text(a.address, style: const TextStyle(fontSize: 14)),
        if (a.landmark.isNotEmpty) Text('${ar ? 'علامة مميزة' : 'Landmark'}: ${a.landmark}', style: sub),
        if (details.isNotEmpty) Text(details, style: sub),
        if (a.lat != null && a.lng != null) ...[
          const SizedBox(height: 8),
          IgnorePointer(child: LocationMap(lat: a.lat!, lng: a.lng!, height: mapHeight)),
        ],
      ]),
    );
  }
}

/// What the picker returns: a saved address, or "add a new one".
class AddressChoice {
  final SavedAddress? address;
  const AddressChoice(this.address);
  bool get addNew => address == null;
}

Future<AddressChoice?> pickAddress(BuildContext context, {int? selectedId}) {
  return showModalBottomSheet<AddressChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PickerSheet(selectedId: selectedId),
  );
}

class _PickerSheet extends StatelessWidget {
  final int? selectedId;
  const _PickerSheet({this.selectedId});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return ListenableBuilder(
      listenable: addresses,
      builder: (context, _) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            Center(child: Text(ar ? 'اختر العنوان' : 'Choose the address', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            const SizedBox(height: 12),
            for (final a in addresses.items) ...[
              InkWell(
                key: ValueKey('addr_${a.id}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.pop(context, AddressChoice(a)),
                child: AddressCard(a: a, selected: a.id == selectedId, mapHeight: 90),
              ),
              Row(children: [
                if (!a.isDefault)
                  TextButton.icon(
                    onPressed: () => addresses.setDefault(a),
                    icon: const Icon(Icons.star_border, size: 18),
                    label: Text(ar ? 'اجعله الافتراضي' : 'Make default'),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: ar ? 'تعديل' : 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddressEditScreen(address: a))),
                ),
                IconButton(
                  tooltip: ar ? 'حذف' : 'Delete',
                  icon: Icon(Icons.delete_outline, color: Brand.heartRed),
                  onPressed: () => confirmDeleteAddress(context, a),
                ),
              ]),
            ],
            OutlinedButton.icon(
              key: const ValueKey('addrAddNew'),
              onPressed: () => Navigator.pop(context, const AddressChoice(null)),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(ar ? 'إضافة عنوان جديد' : 'Add a new address'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Edit one saved address (text, landmark, floor, apartment, label, map pin).
class AddressEditScreen extends StatefulWidget {
  final SavedAddress address;
  const AddressEditScreen({super.key, required this.address});
  @override
  State<AddressEditScreen> createState() => _AddressEditScreenState();
}

class _AddressEditScreenState extends State<AddressEditScreen> {
  late final address = TextEditingController(text: widget.address.address);
  late final landmark = TextEditingController(text: widget.address.landmark);
  late final floor = TextEditingController(text: widget.address.floor);
  late final apartment = TextEditingController(text: widget.address.apartment);
  late String label = widget.address.label;
  late double? lat = widget.address.lat, lng = widget.address.lng;
  bool locating = false, saving = false;

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _locate() async {
    setState(() => locating = true);
    try {
      final p = await captureLocation();
      if (mounted) setState(() { lat = p.lat; lng = p.lng; });
    } on LocationException catch (e) {
      if (mounted) _toast(e.text(i18n.isAr));
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _save() async {
    final ar = i18n.isAr;
    if (address.text.trim().length < 3) {
      _toast(ar ? 'اكتب العنوان (٣ حروف على الأقل)' : 'Enter the address (at least 3 characters)');
      return;
    }
    setState(() => saving = true);
    final a = widget.address
      ..label = label
      ..address = address.text.trim()
      ..landmark = landmark.text.trim()
      ..floor = floor.text.trim()
      ..apartment = apartment.text.trim()
      ..lat = lat
      ..lng = lng;
    try {
      await addresses.save(a);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => saving = false);
        _toast(e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    Widget tf(TextEditingController c, String l, IconData i) => Padding(
        padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, decoration: InputDecoration(labelText: l, prefixIcon: Icon(i))));
    return Scaffold(
      appBar: TAppBar(title: Text(widget.address.id == 0 ? (ar ? 'عنوان جديد' : 'New address') : (ar ? 'تعديل العنوان' : 'Edit address'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AddressLabelChips(value: label, onChanged: (v) => setState(() => label = v)),
        const SizedBox(height: 12),
        tf(address, ar ? 'العنوان بالتفصيل' : 'Full address', Icons.home),
        tf(landmark, ar ? 'علامة مميزة' : 'Landmark', Icons.flag),
        Row(children: [
          Expanded(child: tf(floor, ar ? 'الدور' : 'Floor', Icons.stairs)),
          const SizedBox(width: 10),
          Expanded(child: tf(apartment, ar ? 'رقم الشقة' : 'Apartment no.', Icons.meeting_room)),
        ]),
        if (lat != null && lng != null) ...[LocationMap(lat: lat!, lng: lng!, height: 140), const SizedBox(height: 8)],
        OutlinedButton.icon(
          onPressed: locating ? null : _locate,
          icon: locating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location),
          label: Text(lat != null ? (ar ? 'تحديث الموقع الحالي' : 'Update to my current location') : (ar ? 'تسجيل موقعي' : 'Save my location')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: saving ? null : _save, child: Text(ar ? 'حفظ' : 'Save')),
      ]),
    );
  }
}

/// Optional label: البيت / الشغل / none.
class AddressLabelChips extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const AddressLabelChips({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, children: [
        for (final l in addressLabels)
          ChoiceChip(label: Text(l), selected: value == l, onSelected: (s) => onChanged(s ? l : '')),
      ]);
}


Future<void> confirmDeleteAddress(BuildContext context, SavedAddress a) async {
  final ar = i18n.isAr;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(ar ? 'حذف العنوان ده؟' : 'Delete this address?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ar ? 'رجوع' : 'Back')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ar ? 'حذف' : 'Delete')),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await addresses.remove(a);
  } on ApiException catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// "عناويني" under More: see, add, edit, delete and choose the default address.
class MyAddressesScreen extends StatefulWidget {
  const MyAddressesScreen({super.key});
  @override
  State<MyAddressesScreen> createState() => _MyAddressesScreenState();
}

class _MyAddressesScreenState extends State<MyAddressesScreen> {
  @override
  void initState() {
    super.initState();
    addresses.load().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return ListenableBuilder(
      listenable: addresses,
      builder: (context, _) => Scaffold(
        appBar: TAppBar(title: Text(ar ? 'عناويني' : 'My addresses')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (addresses.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text(ar ? 'مفيش عناوين محفوظة. هنحفظ عنوانك أول ما تطلب خدمة.' : 'No saved addresses yet. We save your address with your first order.',
                  textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context)))),
            ),
          for (final a in addresses.items) ...[
            AddressCard(a: a, mapHeight: 100),
            Row(children: [
              if (!a.isDefault)
                TextButton.icon(onPressed: () => addresses.setDefault(a), icon: const Icon(Icons.star_border, size: 18), label: Text(ar ? 'اجعله الافتراضي' : 'Make default')),
              const Spacer(),
              IconButton(
                key: ValueKey('editAddr_${a.id}'),
                tooltip: ar ? 'تعديل' : 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddressEditScreen(address: a))),
              ),
              IconButton(tooltip: ar ? 'حذف' : 'Delete', icon: Icon(Icons.delete_outline, color: Brand.heartRed), onPressed: () => confirmDeleteAddress(context, a)),
            ]),
            const SizedBox(height: 4),
          ],
          OutlinedButton.icon(
            key: const ValueKey('addAddressBtn'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddressEditScreen(address: SavedAddress(id: 0, address: '')))),
            icon: const Icon(Icons.add_location_alt_outlined),
            label: Text(ar ? 'إضافة عنوان جديد' : 'Add a new address'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ]),
      ),
    );
  }
}
