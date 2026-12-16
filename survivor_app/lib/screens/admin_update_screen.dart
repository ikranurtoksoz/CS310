import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/route_document.dart';
import '../models/admin_entry.dart';
import '../models/meal.dart';
import '../providers/admin_provider.dart';
import '../providers/user_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

/// "Admin: update data" form (wireframe 10) with Menu item / Timetable entry
/// tabs and a "Saved" panel that appears over the same form.
/// Entries are created, edited and deleted through [AdminProvider].
class AdminUpdateScreen extends StatefulWidget {
  const AdminUpdateScreen({super.key});

  @override
  State<AdminUpdateScreen> createState() => _AdminUpdateScreenState();
}

class _AdminUpdateScreenState extends State<AdminUpdateScreen> {
  int _tab = 0;
  int _formGeneration = 0; // bumped to clear or refill the forms
  AdminEntry? _editing;

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _resetForm([AdminEntry? editing]) => setState(() {
    _editing = editing;
    if (editing != null) _tab = editing is MenuEntry ? 0 : 1;
    _formGeneration++;
  });

  /// Writes the entry, then shows the confirmation dialog.
  Future<void> _submit(AdminEntry entry, String message) async {
    final ok = await context.read<AdminProvider>().save(
      entry,
      context.read<UserProvider>().profile,
    );
    if (!mounted) return;
    if (!ok) {
      _snack('Could not save, try again');
      return;
    }
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Saved'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Add another'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (done == true) {
      Navigator.of(context).pop();
    } else {
      _resetForm();
    }
  }

  Future<void> _delete(AdminEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text(entry.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await context.read<AdminProvider>().delete(
      entry.id,
      context.read<UserProvider>().profile,
    );
    if (!mounted) return;
    if (ok && _editing?.id == entry.id) _resetForm();
    _snack(ok ? 'Entry deleted' : 'Could not delete, try again');
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final editing = _editing;

    return Scaffold(
      appBar: AppBar(title: const Text('Admin: update data')),
      body: !user.isAdmin
          ? const Center(child: Text('Only admins can update data'))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _Tabs(
                    selected: _tab,
                    onSelect: (i) => setState(() => _tab = i),
                  ),
                  const SizedBox(height: 16),
                  IndexedStack(
                    index: _tab,
                    children: [
                      _MenuItemForm(
                        key: ValueKey('menu$_formGeneration'),
                        initial: editing is MenuEntry ? editing : null,
                        editor: user.profile!.email,
                        onSubmit: _submit,
                      ),
                      _TimetableForm(
                        key: ValueKey('time$_formGeneration'),
                        initial: editing is TimetableEntry ? editing : null,
                        routes: context.watch<AdminProvider>().routes,
                        editor: user.profile!.email,
                        onSubmit: _submit,
                      ),
                    ],
                  ),
                  if (editing != null)
                    TextButton(
                      onPressed: () => _resetForm(),
                      child: const Text('Cancel editing'),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    'Recent edits',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  _RecentEdits(onEdit: _resetForm, onDelete: _delete),
                ],
              ),
            ),
    );
  }
}

class _RecentEdits extends StatelessWidget {
  const _RecentEdits({required this.onEdit, required this.onDelete});

  final ValueChanged<AdminEntry> onEdit;
  final ValueChanged<AdminEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    if (admin.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (admin.error != null) {
      return Column(
        children: [
          Text(admin.error!),
          TextButton(onPressed: admin.load, child: const Text('Retry')),
        ],
      );
    }
    if (admin.entries.isEmpty) return const Text('No edits yet');
    return Column(
      children: [
        for (final e in admin.entries)
          InfoCard(
            onTap: () => onEdit(e),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        e.subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDelete(e),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const labels = ['Menu item', 'Timetable entry'];
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.highlight,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: i == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: i == selected
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

InputDecoration _decoration(String hint, {Widget? suffix}) => InputDecoration(
  hintText: hint,
  hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
  suffixIcon: suffix,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppTheme.divider),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppTheme.divider),
  ),
  errorStyle: const TextStyle(color: Color(0xFFC62828), fontSize: 12),
);

String? _required(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Required' : null;

String _fmtPrice(double p) =>
    p == p.roundToDouble() ? p.toStringAsFixed(0) : p.toStringAsFixed(2);

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

Widget _gap() => const SizedBox(height: 12);

typedef _Submit = void Function(AdminEntry entry, String message);

String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

String _fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

class _MenuItemForm extends StatefulWidget {
  const _MenuItemForm({
    super.key,
    required this.initial,
    required this.editor,
    required this.onSubmit,
  });

  final MenuEntry? initial;
  final String editor;
  final _Submit onSubmit;

  @override
  State<_MenuItemForm> createState() => _MenuItemFormState();
}

class _MenuItemFormState extends State<_MenuItemForm> {
  static const _categories = [
    'Çorba',
    'Ana Yemek',
    'Yan Yemek',
    'Tatlı',
    'Salata',
    'Kahvaltı',
    'Makarna',
    'Pide',
    'Tavuk',
    'Et',
    'Burger',
    'Dürüm',
    'Tost',
    'Atıştırmalık',
  ];

  final _formKey = GlobalKey<FormState>();
  final _dateCtrl = TextEditingController();
  final _dish = TextEditingController();
  final _price = TextEditingController();
  DiningLocation? _location;
  String? _category;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    if (e == null) return;
    _location = e.location;
    _category = _categories.contains(e.category) ? e.category : null;
    _date = e.date;
    _dateCtrl.text = _fmtDate(e.date);
    _dish.text = e.name;
    _price.text = _fmtPrice(e.priceTl);
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _dish.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final earliest = now.subtract(const Duration(days: 30));
    final current = _date ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: current,
      // An old entry being edited must still be inside the picker's range.
      firstDate: current.isBefore(earliest) ? current : earliest,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) {
      _date = d;
      _dateCtrl.text = _fmtDate(d);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final entry = MenuEntry(
      id: widget.initial?.id ?? _newId(),
      location: _location!,
      date: _date!,
      category: _category!,
      name: _dish.text.trim(),
      priceTl: double.parse(_price.text.trim().replaceAll(',', '.')),
      updatedAt: DateTime.now(),
      updatedBy: widget.editor,
    );
    final verb = widget.initial == null ? 'added to' : 'updated at';
    widget.onSubmit(
      entry,
      '${entry.name} (${_fmtPrice(entry.priceTl)} TL) was $verb '
      '${entry.location.label} for ${_date!.day} ${_months[_date!.month - 1]}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          DropdownButtonFormField<DiningLocation>(
            initialValue: _location,
            isExpanded: true,
            decoration: _decoration('Location (Yemekhane / Küçükev / Piazza)'),
            items: [
              for (final l in DiningLocation.values)
                DropdownMenuItem(value: l, child: Text(l.label)),
            ],
            onChanged: (v) => _location = v,
            validator: (v) => v == null ? 'Required' : null,
          ),
          _gap(),
          TextFormField(
            controller: _dateCtrl,
            readOnly: true,
            onTap: _pickDate,
            decoration: _decoration('Date (date picker)'),
            validator: _required,
          ),
          _gap(),
          TextFormField(
            controller: _dish,
            decoration: _decoration('Dish name'),
            validator: _required,
          ),
          _gap(),
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration('Price (TL)'),
            validator: (v) {
              final p = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
              if (p == null || !p.isFinite || p < 0) {
                return 'Must be a non-negative number';
              }
              return null;
            },
          ),
          _gap(),
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            decoration: _decoration('Category'),
            items: [
              for (final c in _categories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => _category = v,
            validator: (v) => v == null ? 'Required' : null,
          ),
          _gap(),
          ActionButton(
            label: 'Save',
            color: AppTheme.primaryColor,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _TimetableForm extends StatefulWidget {
  const _TimetableForm({
    super.key,
    required this.initial,
    required this.routes,
    required this.editor,
    required this.onSubmit,
  });

  final TimetableEntry? initial;
  final List<RouteOption> routes;
  final String editor;
  final _Submit onSubmit;

  @override
  State<_TimetableForm> createState() => _TimetableFormState();
}

class _TimetableFormState extends State<_TimetableForm> {
  static const _campus = TimetableEntry.campus;
  static const _directions = ['From Sabancı', 'To Sabancı'];
  static const _dayTypes = TimetableEntry.dayTypes;

  final _formKey = GlobalKey<FormState>();
  final _timeCtrl = TextEditingController();
  String? _route;
  String? _direction;
  String? _dayType;

  List<String> get _routeNames =>
      {for (final r in widget.routes) r.name}.toList();

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    if (e == null) return;
    _route = _routeNames.contains(e.routeName) ? e.routeName : null;
    _direction = _directions[e.outbound ? 0 : 1];
    _dayType = e.dayType;
    _timeCtrl.text = e.time;
  }

  @override
  void dispose() {
    _timeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (t != null) {
      _timeCtrl.text =
          '${t.hour.toString().padLeft(2, '0')}:'
          '${t.minute.toString().padLeft(2, '0')}';
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final outbound = _direction == _directions.first;
    // The route's outbound record tells us its type and far end.
    final route = widget.routes.firstWhere((r) => r.name == _route);
    final entry = TimetableEntry(
      id: widget.initial?.id ?? _newId(),
      routeId: route.id,
      routeName: route.name,
      transportType: route.type,
      origin: outbound ? _campus : route.destination,
      destination: outbound ? route.destination : _campus,
      dayType: _dayType!,
      time: _timeCtrl.text,
      outbound: outbound,
      updatedAt: DateTime.now(),
      updatedBy: widget.editor,
    );
    final verb = widget.initial == null ? 'added' : 'updated';
    widget.onSubmit(entry, '${entry.title} (${entry.subtitle}) was $verb.');
  }

  Widget _dropdown(
    String hint,
    List<String> items,
    String? value,
    ValueChanged<String?> on,
  ) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: _decoration(hint),
      items: [
        for (final i in items) DropdownMenuItem(value: i, child: Text(i)),
      ],
      onChanged: on,
      validator: (v) => v == null ? 'Required' : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          _dropdown('Route', _routeNames, _route, (v) => _route = v),
          _gap(),
          _dropdown(
            'Direction',
            _directions,
            _direction,
            (v) => _direction = v,
          ),
          _gap(),
          _dropdown(
            'Day type (Weekday / Saturday / Sunday)',
            _dayTypes,
            _dayType,
            (v) => _dayType = v,
          ),
          _gap(),
          TextFormField(
            controller: _timeCtrl,
            readOnly: true,
            onTap: _pickTime,
            decoration: _decoration('Departure time (time picker)'),
            validator: _required,
          ),
          _gap(),
          ActionButton(
            label: 'Save',
            color: AppTheme.primaryColor,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
