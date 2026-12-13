import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../home_layout.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import '../store.dart';
import 'settings_layout.dart';

String homeSectionLabel(HomeSection section) => switch (section) {
  HomeSection.animals => l10n.msgIMieiAmici,
  HomeSection.reminder => l10n.msgMuffinTiRicorda,
  HomeSection.activities => l10n.msgProssimeAttivita,
  HomeSection.expenses => l10n.msgSpeseRecenti,
  HomeSection.journal => l10n.journalTitle,
  HomeSection.sitter => l10n.sitterTitle,
  HomeSection.quick => l10n.msgAzioniRapide,
  HomeSection.curiosity => l10n.muffinCuriosities,
  HomeSection.quiz => l10n.muffinQuiz,
  HomeSection.advancedExpenses => l10n.plusExpenseTitle,
  HomeSection.healthReport => l10n.healthReportTitle,
};

class PlusHomeLayoutScreen extends StatelessWidget {
  const PlusHomeLayoutScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => PremiumPurchases.instance.plusAccess
        ? const _HomeLayoutEditor()
        : SettingsPageLayout(
            title: l10n.homeLayoutTitle,
            children: (_, _) => [
              BauPanel(child: Text(l10n.plusAccessRequired)),
            ],
          ),
  );
}

class _HomeLayoutEditor extends StatefulWidget {
  const _HomeLayoutEditor();
  @override
  State<_HomeLayoutEditor> createState() => _HomeLayoutEditorState();
}

class _HomeLayoutEditorState extends State<_HomeLayoutEditor> {
  late List<HomeSection> _order;
  late Set<HomeSection> _hidden;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final layout = context.read<AppStore>().homeLayout;
    _order = List.of(layout.order);
    _hidden = Set.of(layout.hidden);
  }

  void _move(int oldIndex, int newIndex) {
    if (_saving) return;
    setState(() {
      _order.insert(newIndex, _order.removeAt(oldIndex));
    });
  }

  Future<void> _save() async {
    if (_saving || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _saving = true);
    try {
      await context.read<AppStore>().setHomeLayout(
        HomeLayout(order: _order, hidden: _hidden),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.msgSalvataggioNonRiuscito),
          ),
        );
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.homeLayoutTitle,
    children: (_, _) => [
      Center(
        child: Image.asset(
          'assets/muffin_impostazioni.webp',
          height: 100,
          fit: BoxFit.contain,
        ),
      ),
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.homeLayoutHint, style: BauDesign.body),
            const SizedBox(height: 10),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _order.length,
              onReorderItem: _move,
              itemBuilder: (context, index) {
                final section = _order[index];
                final mandatory = section == HomeSection.animals;
                return Padding(
                  key: ValueKey(section),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        enabled: !_saving,
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homeSectionLabel(section),
                              style: BauDesign.body,
                            ),
                            if (mandatory)
                              Text(
                                l10n.homeLayoutRequired,
                                style: BauDesign.body.copyWith(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Switch(
                        value: mandatory || !_hidden.contains(section),
                        onChanged: mandatory || _saving
                            ? null
                            : (visible) => setState(() {
                                if (visible) {
                                  _hidden.remove(section);
                                } else {
                                  _hidden.add(section);
                                }
                              }),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            BauPrimaryButton(
              label: l10n.msgSalva,
              leading: Icons.check,
              onTap: _saving ? null : _save,
            ),
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _order = List.of(const HomeLayout().order);
                      _hidden = Set.of(const HomeLayout().hidden);
                    }),
              child: Text(l10n.msgRipristinaPredefiniti),
            ),
          ],
        ),
      ),
    ],
  );
}
