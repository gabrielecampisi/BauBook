import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../pet_journal.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../utils.dart';
import 'settings_layout.dart';

class PlusJournalScreen extends StatelessWidget {
  const PlusJournalScreen({super.key, this.animalId, this.initialKind});
  final String? animalId;
  final JournalKind? initialKind;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => PremiumPurchases.instance.plusAccess
        ? _JournalView(initialAnimalId: animalId, initialKind: initialKind)
        : SettingsPageLayout(
            title: l10n.journalTitle,
            children: (_, _) => [
              BauPanel(child: Text(l10n.plusAccessRequired)),
            ],
          ),
  );
}

class _JournalView extends StatefulWidget {
  const _JournalView({this.initialAnimalId, this.initialKind});
  final String? initialAnimalId;
  final JournalKind? initialKind;

  @override
  State<_JournalView> createState() => _JournalViewState();
}

class _JournalViewState extends State<_JournalView> {
  late String? _animalId = widget.initialAnimalId;
  JournalKind? _filter;
  DateTime? _day;
  int _visible = 30;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialKind != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final animal = context
            .read<AppStore>()
            .dogs
            .where((d) => d.id == _animalId)
            .firstOrNull;
        if (animal != null) _edit(animal, widget.initialKind!);
      });
    }
  }

  void _edit(Dog animal, JournalKind kind, [JournalRecord? record]) {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _JournalEditor(animalId: animal.id, kind: kind, record: record),
      ),
    );
  }

  Future<void> _delete(Dog animal, JournalRecord record) async {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _busy = true);
    try {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.msgConfermaEliminazione),
          content: Text(l10n.msgEliminareQuestoElemento),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.msgAnnulla),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.msgElimina),
            ),
          ],
        ),
      );
      if (yes == true && mounted && PremiumPurchases.instance.plusAccess) {
        await context.read<AppStore>().deleteJournal(animal.id, record.id);
      }
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final animals = context.watch<AppStore>().dogs;
    final animal =
        animals.where((d) => d.id == _animalId).firstOrNull ??
        animals.firstOrNull;
    final day = _day ?? DateTime.now();
    final entries =
        (animal?.journal ?? const <JournalRecord>[])
            .where(
              (e) =>
                  (_filter == null || e.kind == _filter) &&
                  (_day == null || Entry.dayKey(e.date) == Entry.dayKey(day)),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final meals = JournalMealSummary.forDay(animal?.journal ?? [], day);
    final number = NumberFormat.decimalPattern(L10n.code);
    return SettingsPageLayout(
      title: l10n.journalTitle,
      children: (_, _) => [
        MuffinPerch(
          asset: 'assets/muffin_alimentazione.webp',
          verticalOffset: -5,
          child: BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (animal == null)
                  Text(
                    l10n.msgAggiungiPrimaAlmenoUnAnimale,
                    style: BauDesign.body,
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey(animal.id),
                    initialValue: animal.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.plusExpenseAnimal,
                    ),
                    items: [
                      for (final d in animals)
                        DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            d.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            _animalId = v;
                            _visible = 30;
                          }),
                  ),
                  const SizedBox(height: 16),
                  BauPrimaryButton(
                    label: l10n.journalAddNote,
                    leading: Icons.edit_note,
                    onTap: _busy ? null : () => _edit(animal, JournalKind.note),
                  ),
                  const SizedBox(height: 10),
                  BauSecondaryButton(
                    label: l10n.journalAddMeal,
                    icon: Icons.restaurant_outlined,
                    onTap: _busy ? null : () => _edit(animal, JournalKind.meal),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (animal != null) ...[
          const SizedBox(height: 12),
          BauPanel(
            color: const Color(0xffdff2fd),
            stitch: const Color(0xff7fbbe0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.journalMealSummary, style: BauDesign.title),
                Text(fmtDate(day)),
                const SizedBox(height: 8),
                _stat(l10n.journalMealCount, '${meals.count}'),
                _stat(
                  l10n.journalRecordedQuantity,
                  meals.measuredCount == 0
                      ? '—'
                      : '${number.format(meals.grams)} g',
                ),
                if (meals.count > meals.measuredCount)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l10n.journalMissingQuantity,
                      style: BauDesign.body.copyWith(fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.plusExpenseFilter, style: BauDesign.title),
                const SizedBox(height: 12),
                DateField(
                  label: l10n.msgData,
                  value: _day,
                  lastDate: DateTime.now(),
                  onChanged: (d) => setState(() {
                    _day = d;
                    _visible = 30;
                  }),
                  onClear: () => setState(() {
                    _day = null;
                    _visible = 30;
                  }),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in [
                      (null, l10n.journalAll),
                      (JournalKind.note, l10n.journalNote),
                      (JournalKind.meal, l10n.journalMeal),
                    ])
                      ChoiceChip(
                        label: Text(option.$2),
                        selected: _filter == option.$1,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() {
                                _filter = option.$1;
                                _visible = 30;
                              }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            BauPanel(child: Text(l10n.journalEmpty, style: BauDesign.body)),
          for (final record in entries.take(_visible)) ...[
            BauPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        record.kind == JournalKind.meal
                            ? Icons.restaurant_outlined
                            : Icons.menu_book_outlined,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          record.kind == JournalKind.meal
                              ? l10n.journalMeal
                              : l10n.journalNote,
                          style: BauDesign.title,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.msgModifica,
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _busy
                            ? null
                            : () => _edit(animal, record.kind, record),
                      ),
                      IconButton(
                        tooltip: l10n.msgElimina,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _busy ? null : () => _delete(animal, record),
                      ),
                    ],
                  ),
                  Text(
                    '${fmtDate(record.date)} · ${DateFormat.Hm(L10n.code).format(record.date)}',
                  ),
                  const SizedBox(height: 8),
                  Text(record.text, style: BauDesign.body),
                  if (record.grams case final grams?)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${number.format(grams)} g',
                        style: BauDesign.title,
                      ),
                    ),
                  if (record.notes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(record.notes, style: BauDesign.body),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (entries.length > _visible)
            BauSecondaryButton(
              label: l10n.healthReportMore,
              onTap: () => setState(() => _visible += 30),
            ),
        ],
      ],
    );
  }

  Widget _stat(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(value, style: BauDesign.title.copyWith(fontSize: 17)),
        ),
      ],
    ),
  );
}

class _JournalEditor extends StatefulWidget {
  const _JournalEditor({
    required this.animalId,
    required this.kind,
    this.record,
  });
  final String animalId;
  final JournalKind kind;
  final JournalRecord? record;

  @override
  State<_JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<_JournalEditor> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.record?.text ?? '');
  late final _quantity = TextEditingController(
    text: widget.record?.grams?.toString() ?? '',
  );
  late final _notes = TextEditingController(text: widget.record?.notes ?? '');
  late DateTime _date = widget.record?.date ?? DateTime.now();
  String? _draftId;
  bool _saving = false;

  bool get _meal => widget.kind == JournalKind.meal;
  double? get _grams =>
      double.tryParse(_quantity.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _text.dispose();
    _quantity.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        !PremiumPurchases.instance.plusAccess ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final store = context.read<AppStore>();
      final record = JournalRecord(
        id: widget.record?.id ?? (_draftId ??= store.newId()),
        kind: widget.kind,
        date: _date,
        text: _text.text.trim(),
        grams: _meal ? _grams : null,
        notes: _meal ? _notes.text.trim() : '',
      );
      await store.saveJournal(widget.animalId, record);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) {
      final animal = context
          .watch<AppStore>()
          .dogs
          .where((d) => d.id == widget.animalId)
          .firstOrNull;
      if (!PremiumPurchases.instance.plusAccess || animal == null) {
        return SettingsPageLayout(
          title: l10n.journalTitle,
          children: (_, _) => [
            BauPanel(
              child: Text(
                animal == null
                    ? l10n.msgAggiungiPrimaAlmenoUnAnimale
                    : l10n.plusAccessRequired,
              ),
            ),
          ],
        );
      }
      return SettingsPageLayout(
        title: widget.record != null
            ? l10n.msgModifica
            : (_meal ? l10n.journalAddMeal : l10n.journalAddNote),
        children: (_, _) => [
          MuffinPerch(
            asset: 'assets/muffin_alimentazione.webp',
            verticalOffset: -5,
            child: BauPanel(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(animal.displayName, style: BauDesign.title),
                    const SizedBox(height: 16),
                    DateField(
                      label: l10n.msgData,
                      value: _date,
                      lastDate: _date.isAfter(DateTime.now())
                          ? _date
                          : DateTime.now(),
                      onChanged: (d) => setState(
                        () => _date = DateTime(
                          d.year,
                          d.month,
                          d.day,
                          _date.hour,
                          _date.minute,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: Text(
                        '${l10n.msgOrario}: ${DateFormat.Hm(L10n.code).format(_date)}',
                      ),
                      onPressed: _saving
                          ? null
                          : () async {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(_date),
                              );
                              if (time != null && mounted) {
                                setState(
                                  () => _date = DateTime(
                                    _date.year,
                                    _date.month,
                                    _date.day,
                                    time.hour,
                                    time.minute,
                                  ),
                                );
                              }
                            },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _text,
                      enabled: !_saving,
                      decoration: InputDecoration(
                        labelText: _meal
                            ? l10n.journalFood
                            : l10n.journalObservation,
                      ),
                      minLines: _meal ? 1 : 4,
                      maxLines: _meal ? 2 : 8,
                      maxLength: _meal
                          ? JournalRecord.maxFoodLength
                          : JournalRecord.maxTextLength,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.journalRequired
                          : null,
                    ),
                    if (_meal) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _quantity,
                        enabled: !_saving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.journalQuantity,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final grams = _grams;
                          return grams == null ||
                                  !grams.isFinite ||
                                  grams <= 0 ||
                                  grams > 1000000
                              ? l10n.journalInvalidQuantity
                              : null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _notes,
                        enabled: !_saving,
                        minLines: 2,
                        maxLines: 5,
                        decoration: InputDecoration(labelText: l10n.msgNote),
                        maxLength: JournalRecord.maxTextLength,
                      ),
                    ],
                    const SizedBox(height: 16),
                    BauPrimaryButton(
                      label: l10n.msgSalva,
                      busy: _saving,
                      onTap: _saving ? null : _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
