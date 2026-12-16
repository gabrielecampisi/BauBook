import '../vet_maps.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// table_calendar importa ancora il vecchio package:flutter/material.dart (copia
// separata di Material): i suoi InkWell cercano quel Material, non quello di
// material_ui, quindi serve un ponte attorno al calendario.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material, MaterialType;
import 'package:share_plus/share_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'image_editor_screen.dart';

import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_file_image.dart';
import '../app_files.dart';
import '../bau_design.dart';
import '../appearance.dart';
import '../premium_purchases.dart';
import '../models.dart';
import '../screenshot_mode.dart';
import 'pdf_options_screen.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../regional_formats.dart';
import 'assistant_screen.dart';
import 'dog_form_screen.dart';
import 'expenses_screen.dart';
import 'plus_journal_screen.dart';
import 'plus_pet_sitter_screen.dart';
import 'qr_screen.dart';
import '../dictation.dart';
import '../whatsapp_icon.dart';
import '../l10n.dart';

/// Stile compatto per i pulsanti azione delle schede (Calendario/Modifica/Elimina).
ButtonStyle _entryActionStyle([Color? color]) => TextButton.styleFrom(
  foregroundColor: color,
  padding: const EdgeInsets.symmetric(horizontal: 9),
  minimumSize: const Size(0, 40),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  visualDensity: VisualDensity.compact,
  textStyle: const TextStyle(
    fontFamily: 'Baloo2',
    fontSize: 13,
    fontWeight: FontWeight.w600,
  ),
);

/// Apre il calendario di sistema (Android/iOS) sull'evento da confermare.
/// Su web/desktop condivide invece un file .ics. Restituisce false se annullato.
Future<bool> addToSystemCalendar(String dogName, Entry e) async {
  final day = e.nextDate!;
  final what = e.displayTitle;
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    final start = DateTime(day.year, day.month, day.day, 9);
    try {
      return await Add2Calendar.addEvent2Cal(
        Event(
          title: '$dogName: $what',
          description: e.notes.isEmpty ? null : e.notes,
          startDate: start,
          endDate: start.add(const Duration(hours: 1)),
          allDay: false,
          iosParams: const IOSParams(reminder: Duration(days: 1)),
        ),
      );
    } catch (_) {
      // Plugin non disponibile (o nessuna app calendario): lo segnala chi chiama.
      return false;
    }
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          utf8.encode(icsForEntry(dogName, what, day)),
          mimeType: 'text/calendar',
          name: 'scadenza.ics',
        ),
      ],
      fileNameOverrides: ['scadenza.ics'],
    ),
  );
  return true;
}

IconData typeIcon(EntryType t) => switch (t) {
  EntryType.vaccine => Icons.vaccines_outlined,
  EntryType.parasite => Icons.bug_report_outlined,
  EntryType.deworming => Icons.pest_control_outlined,
  EntryType.weight => Icons.monitor_weight_outlined,
  EntryType.analysis => Icons.science_outlined,
  EntryType.therapy => Icons.medication_outlined,
  EntryType.visit => Icons.medical_services_outlined,
  EntryType.surgery => Icons.healing_outlined,
  EntryType.fivfelv => Icons.coronavirus_outlined,
};

/// Maschera un dato personale quando la build è fatta per gli screenshot.
String _mask(String v) =>
    maskSensitive ? '•' * v.length.clamp(4, 20).toInt() : v;

/// Select an animal without pushing another detail route or changing tabs.
class _AnimalTitle extends StatelessWidget {
  final Dog dog;
  final ValueChanged<String> onChanged;
  final bool catsOnly;
  const _AnimalTitle({
    required this.dog,
    required this.onChanged,
    this.catsOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final dogs = context.watch<AppStore>().dogs;
    if (dogs.length < 2) return BauTitle(dog.displayName);
    return Tooltip(
      message: l10n.switchAnimal,
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () async {
            final selected = await showDialog<String>(
              context: context,
              builder: (dialogContext) => SimpleDialog(
                title: Text(l10n.switchAnimal),
                children: [
                  for (final d in dogs)
                    ListTile(
                      enabled: !catsOnly || d.type == AnimalType.cat,
                      leading: Icon(Icons.pets, color: BauDesign.brown),
                      title: Text(d.displayName),
                      trailing: d.id == dog.id
                          ? const Icon(Icons.check, color: BauDesign.action)
                          : null,
                      selected: d.id == dog.id,
                      onTap: catsOnly && d.type != AnimalType.cat
                          ? null
                          : () => Navigator.pop(dialogContext, d.id),
                    ),
                ],
              ),
            );
            if (context.mounted && selected != null && selected != dog.id) {
              onChanged(selected);
            }
          },
          child: BauTitle(dog.displayName, dropdown: true),
        ),
      ),
    );
  }
}

class DogDetailScreen extends StatefulWidget {
  final String dogId;
  const DogDetailScreen({super.key, required this.dogId});
  @override
  State<DogDetailScreen> createState() => _DogDetailScreenState();
}

class _DogDetailScreenState extends State<DogDetailScreen> {
  int _tab = 0;
  late String _dogId = widget.dogId;

  void _switchDog(String id) {
    if (!mounted || _dogId == id) return;
    for (final controller in _scrolls) {
      if (controller.hasClients) controller.jumpTo(0);
    }
    setState(() => _dogId = id);
  }

  final _scrolls = List.generate(4, (_) => ScrollController());

  @override
  void dispose() {
    for (final c in _scrolls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final dog = store.dogs.where((d) => d.id == _dogId).firstOrNull;
    if (dog == null) return const Scaffold();
    final inset = MediaQuery.paddingOf(context).top + kToolbarHeight;
    void edit() => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DogFormScreen(dog: dog)),
    );
    Future<void> delete() async {
      final ok = await confirmDelete(
        context,
        l10n.deleteAnimalConfirmation(dog.displayName),
      );
      if (!ok || !context.mounted) return;
      await store.deleteDog(dog);
      if (context.mounted) Navigator.pop(context);
    }

    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const Center(child: BauBackButton()),
        titleSpacing: 0,
        title: Padding(
          padding: EdgeInsets.only(
            left:
                (_muffinGeometry(MediaQuery.sizeOf(context).width - 32, 0).m -
                        2)
                    .clamp(0.0, 104.0),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: _AnimalTitle(dog: dog, onChanged: _switchDog),
          ),
        ),
        actions: [
          Tooltip(
            message: l10n.msgEsportaLibrettoPDF,
            child: Semantics(
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => openDogPdfOptions(context, dog),
                  child: Ink(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFF74736), Color(0xFFB3261E)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BauDesign.shadow],
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.picture_as_pdf,
                          color: Colors.white,
                          size: 19,
                        ),
                        Text(
                          'PDF',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _Summary(
            key: ValueKey(dog.id),
            dog: dog,
            onEdit: edit,
            onDelete: delete,
            scroll: _scrolls[0],
          ),
          _HealthPage(
            dog: dog,
            scroll: _scrolls[1],
            inset: inset,
            onDogChanged: _switchDog,
          ),
          EntryList(
            key: ValueKey(dog.id),
            dog: dog,
            type: EntryType.weight,
            scroll: _scrolls[2],
            inset: inset,
          ),
          EntryList(
            key: ValueKey(dog.id),
            dog: dog,
            type: EntryType.analysis,
            scroll: _scrolls[3],
            inset: inset,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.0,
                  child: _nav(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10, bottom: 4),
                child: _AgentBubble(onTap: () => openAssistant(context)),
              ),
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final g = _muffinGeometry(
          box.maxWidth - 32,
          MediaQuery.paddingOf(context).top + kToolbarHeight,
        );
        return Stack(
          children: [
            scaffold,
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _scrolls[_tab],
                builder: (_, _) => Stack(
                  children: [
                    Positioned(
                      left: 54,
                      top:
                          g.gap -
                          (_scrolls[_tab].hasClients
                              ? _scrolls[_tab].offset
                              : 0),
                      width: g.m,
                      height: g.m,
                      child: IgnorePointer(
                        child: Image.asset(
                          const [
                            'assets/muffin_wizard_2.webp',
                            'assets/muffin_salute.webp',
                            'assets/muffin_peso.webp',
                            'assets/muffin_analisi.webp',
                          ][_tab],
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _nav() => NavigationBar(
    height: 68,
    selectedIndex: _tab,
    onDestinationSelected: (i) => setState(() => _tab = i),
    backgroundColor: Pal.cream,
    elevation: 0,
    indicatorColor: Pal.tint,
    labelTextStyle: WidgetStateProperty.resolveWith(
      (s) => TextStyle(
        fontSize: 11.5,
        fontWeight: s.contains(WidgetState.selected)
            ? FontWeight.bold
            : FontWeight.normal,
        color: s.contains(WidgetState.selected) ? Pal.action : Pal.muted,
      ),
    ),
    destinations: [
      NavigationDestination(
        icon: Icon(Icons.pets_outlined),
        selectedIcon: Icon(Icons.pets, color: Pal.blue),
        label: l10n.msgRiepilogo,
      ),
      NavigationDestination(
        icon: Icon(Icons.health_and_safety_outlined),
        selectedIcon: Icon(Icons.health_and_safety, color: Pal.blue),
        label: l10n.msgSalute,
      ),
      NavigationDestination(
        icon: Icon(Icons.monitor_weight_outlined),
        selectedIcon: Icon(Icons.monitor_weight, color: Pal.blue),
        label: l10n.msgPeso,
      ),
      NavigationDestination(
        icon: Icon(Icons.science_outlined),
        selectedIcon: Icon(Icons.science, color: Pal.blue),
        label: l10n.msgAnalisi,
      ),
    ],
  );
}

Future<bool> confirmDelete(BuildContext context, String msg) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(l10n.msgConfermaEliminazione),
      content: Text(tr(msg)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.msgAnnulla),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.msgElimina, style: TextStyle(color: Pal.red)),
        ),
      ],
    ),
  );
  return r ?? false;
}

// ---------------------------------------------------------------- Riepilogo

List<String> _healthRows(Dog d) => [
  if (d.sex.isNotEmpty)
    '${l10n.msgSesso}: ${displayKnownValue(d.sex, const ['Maschio', 'Femmina'])}${d.neutered ? ' (${l10n.msgSterilizzato})' : ''}',
  if (d.coat.isNotEmpty) '${l10n.msgMantello}: ${d.coat}',
  if (d.tattoo.isNotEmpty) '${l10n.msgTatuaggio}: ${d.tattoo}',
  if (d.bloodType.isNotEmpty)
    '${l10n.msgGruppoSanguigno}: ${displayKnownValue(d.bloodType, bloodTypesFor(d.type))}',
  if (d.allergies.isNotEmpty) '${l10n.msgAllergie}: ${d.allergies}',
  if (d.conditions.isNotEmpty) '${l10n.msgPatologie}: ${d.conditions}',
  if (d.chipDate != null) l10n.msgMicrochipApplicatoIlD(fmtDate(d.chipDate!)),
  if (d.registryDate != null)
    '${(d.isCat ? l10n.msgIscrizioneAnagrafeFelina : l10n.msgIscrizioneAnagrafe)}: ${fmtDate(d.registryDate!)}',
];

bool _hasHealth(Dog d) => _healthRows(d).isNotEmpty;

({double m, double head, double gap}) _muffinGeometry(
  double width,
  double inset,
) {
  final m = (width * .27).clamp(92.0, 140.0);
  final head = m * (.96 - .045);
  final top = inset + 4 > head + 2 ? inset + 4 : head + 2;
  return (m: m, head: head, gap: top - head);
}

/// Pannello di intestazione condiviso con la scheda Salute.
Widget _tabPanel(
  IconData icon,
  String title, {
  String? subtitle,
  Widget? trailing,
}) => BauPanel(
  color: const Color(0xffdff2fd),
  stitch: const Color(0xff7fbbe0),
  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
  child: Row(
    children: [
      Icon(icon, color: BauDesign.brown, size: 28),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(title), style: BauDesign.title.copyWith(fontSize: 22)),
            if (subtitle != null)
              Text(
                tr(subtitle),
                style: BauDesign.body.copyWith(
                  fontSize: 13,
                  color: BauDesign.brown,
                ),
              ),
          ],
        ),
      ),
      ?trailing,
    ],
  ),
);

/// Intestazione delle tab Salute/Peso/Analisi: pannello ai piedi di Muffin.
Widget _tabTop(
  double inset,
  IconData icon,
  String title, {
  String? subtitle,
  Widget? trailing,
}) => LayoutBuilder(
  builder: (context, box) {
    final g = _muffinGeometry(box.maxWidth, inset);
    return Padding(
      padding: EdgeInsets.only(top: g.gap + g.head),
      child: _tabPanel(icon, title, subtitle: subtitle, trailing: trailing),
    );
  },
);

/// Nelle sottoschede sanitarie Muffin scorre insieme al pannello, con
/// dimensione, allineamento e sovrapposizione identici alla scheda Salute.
Widget _healthEntryTop(EntryType type, String subtitle, double inset) =>
    LayoutBuilder(
      builder: (context, box) {
        final g = _muffinGeometry(box.maxWidth, inset);
        // Compensa il margine trasparente inferiore delle immagini (640 px).
        final pawOffset = switch (type) {
          EntryType.parasite => 42,
          EntryType.deworming => 24,
          _ => 0,
        };
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: EdgeInsets.only(top: g.gap + g.head),
              child: _tabPanel(
                typeIcon(type),
                type.label,
                subtitle: tr(subtitle),
              ),
            ),
            Positioned(
              left: 38,
              top: g.gap + g.m * pawOffset / 640,
              width: g.m,
              height: g.m,
              child: IgnorePointer(
                child: Image.asset(
                  switch (type) {
                    EntryType.vaccine => 'assets/muffin_vaccini.webp',
                    EntryType.parasite => 'assets/muffin_antiparassitari.webp',
                    EntryType.deworming => 'assets/muffin_sverminazione.webp',
                    EntryType.therapy => 'assets/muffin_terapie.webp',
                    EntryType.visit => 'assets/muffin_visite.webp',
                    EntryType.surgery => 'assets/muffin_chirurgia.webp',
                    _ => 'assets/muffin_salute.webp',
                  },
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ],
        );
      },
    );

class _Summary extends StatefulWidget {
  final Dog dog;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;
  final ScrollController scroll;
  const _Summary({
    super.key,
    required this.dog,
    required this.onEdit,
    required this.onDelete,
    required this.scroll,
  });
  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> {
  DateTime _focused = DateTime.now();
  DateTime? _selected;

  Widget _recordAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      backgroundColor: BauDesign.cream,
      side: BorderSide(color: color),
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );

  /// Muffin (wizard_2) con le zampe appoggiate sul bordo del primo box; la testa
  /// sale dietro la barra superiore, come nel riferimento.
  Widget _muffinBlock(Widget card) => LayoutBuilder(
    builder: (context, box) {
      final g = _muffinGeometry(
        box.maxWidth,
        MediaQuery.paddingOf(context).top,
      );
      return Padding(
        padding: EdgeInsets.only(top: g.gap + g.head),
        child: card,
      );
    },
  );

  Widget _identityPanel(
    BuildContext context,
    Dog dog,
    Entry? lastWeight,
    Entry? lastPar,
  ) {
    const white = Colors.white;
    Widget line(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: white, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${tr(label)}: '),
                  TextSpan(
                    text: value,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              style: BauDesign.body.copyWith(
                color: white,
                fontSize: 14,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
    Widget rule() => Container(
      margin: const EdgeInsets.only(top: 9),
      height: 1.5,
      color: const Color(0x99ffffff),
    );

    final hasVet =
        dog.vetName.isNotEmpty ||
        dog.vetPhone.isNotEmpty ||
        dog.vetAddress.isNotEmpty ||
        dog.vetMobile.isNotEmpty;
    Future<void> launchContact(Uri? uri) async {
      bool ok = false;
      if (uri != null) {
        try {
          ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {}
      }
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.msgImpossibileAprireIlContatto),
          ),
        );
      }
    }

    Widget contactIcon(
      Widget Function(Color color) icon,
      String tooltip,
      VoidCallback onTap, {
      Color color = const Color(0xff1b5fb4),
    }) => Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(child: icon(color)),
            ),
          ),
        ),
      ),
    );

    Widget phone(String number, {bool mobile = false}) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Icon(
            mobile ? Icons.phone_android_outlined : Icons.phone_outlined,
            color: white,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _mask(number),
              style: BauDesign.body.copyWith(
                color: white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 8),
          contactIcon(
            (c) => Icon(Icons.call, color: c, size: 22),
            (mobile ? l10n.msgChiamaCellulare : l10n.msgChiamaFisso),
            () => launchContact(Uri(scheme: 'tel', path: number)),
          ),
          if (mobile) ...[
            const SizedBox(width: 8),
            contactIcon(
              (c) => WhatsAppIcon(size: 24, color: c),
              'WhatsApp',
              () => launchContact(whatsappUri(number)),
              color: const Color(0xff128c7e),
            ),
          ],
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: BauPalette.of(context).actionGradient(
          const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff2f86dc), Color(0xff1b5fb4)],
          ),
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xffbfe3fb), width: 2.5),
        boxShadow: const [BauDesign.shadow],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dog.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: BauDesign.title.copyWith(
                        color: white,
                        fontSize: 32,
                        height: 1.05,
                      ),
                    ),
                    Text(
                      dog.breed.isEmpty ? l10n.msgRazzaNonIndicata : dog.breed,
                      style: BauDesign.body.copyWith(
                        color: white,
                        fontSize: 16,
                      ),
                    ),
                    rule(),
                    line(
                      Icons.calendar_month_outlined,
                      dog.isCat ? 'Nata il' : 'Nato il',
                      '${fmtDate(dog.birthDate)} (${dog.age})',
                    ),
                    if (dog.microchip.isNotEmpty)
                      line(Icons.memory, 'Microchip', _mask(dog.microchip)),
                    if (lastWeight != null)
                      line(
                        Icons.monitor_weight_outlined,
                        'Ultimo peso',
                        '${lastWeight.value == null ? '—' : RegionalFormats.current.weightText(lastWeight.value!)} · ${fmtDate(lastWeight.date)}',
                      ),
                    if (lastPar != null)
                      line(
                        Icons.bug_report_outlined,
                        'Ultimo antiparassitario',
                        '${lastPar.title.isEmpty ? l10n.msgSomministrato : lastPar.title} · ${fmtDate(lastPar.date)}',
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  _PetPhoto(
                    dog: dog,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DogFormScreen(dog: dog),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width < 370
                        ? 96.0
                        : 112.0,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: const Color(0xffb3261e),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 19),
                      label: const Text('PDF'),
                      onPressed: () => openDogPdfOptions(context, dog),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (hasVet) ...[
            rule(),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.local_hospital_outlined,
                  color: white,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: l10n.msgVeterinario),
                        if (dog.vetName.isNotEmpty) ...[
                          const TextSpan(text: ': '),
                          TextSpan(
                            text: _mask(dog.vetName),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ],
                    ),
                    style: BauDesign.body.copyWith(color: white, fontSize: 16),
                  ),
                ),
              ],
            ),
            if (dog.vetAddress.trim().isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.place, color: white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _mask(dog.vetAddress),
                      style: BauDesign.body.copyWith(color: white),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.msgNavigazione,
                    onPressed: () => openVetNavigation(context, dog.vetAddress),
                    icon: const Icon(Icons.directions, color: white),
                  ),
                ],
              ),
            if (dog.vetPhone.trim().isNotEmpty &&
                dog.vetPhone.trim() != dog.vetMobile.trim())
              phone(dog.vetPhone),
            if (dog.vetMobile.isNotEmpty) phone(dog.vetMobile, mobile: true),
          ],
        ],
      ),
    );
  }

  List<({Entry e, String label})> _eventsOn(DateTime day) {
    bool same(DateTime? a) =>
        a != null &&
        a.year == day.year &&
        a.month == day.month &&
        a.day == day.day;
    final out = <({Entry e, String label})>[];
    for (final e in widget.dog.entries) {
      if (e.isAppointment) {
        if (same(e.date)) {
          out.add((e: e, label: 'Visita programmata'));
        }
        continue;
      }
      if (same(e.date)) {
        out.add((
          e: e,
          label: e.type == EntryType.therapy ? 'Inizio terapia' : 'Eseguito',
        ));
      }
      if (same(e.nextDate)) out.add((e: e, label: 'Scadenza'));
      if (same(e.endDate)) out.add((e: e, label: 'Fine terapia'));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final dog = widget.dog;
    final lastWeight = dog.latest(EntryType.weight);
    final lastPar = dog.latest(EntryType.parasite);
    final upcoming = dog.upcoming;
    final today = DateTime.now();
    final active = dog
        .of(EntryType.therapy)
        .where(
          (t) =>
              !t.date.isAfter(today) &&
              (t.endDate == null ||
                  !t.endDate!.isBefore(
                    DateTime(today.year, today.month, today.day),
                  )),
        )
        .toList();
    final sel = _selected == null
        ? <({Entry e, String label})>[]
        : _eventsOn(_selected!);
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: _muffinBlock(
            _identityPanel(context, dog, lastWeight, lastPar),
          ),
        ),
        if (_hasHealth(dog))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: BauPanel(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBadge(
                        Icons.health_and_safety_outlined,
                        Pal.cyan,
                        size: 34,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.msgSchedaSanitaria,
                          style: const TextStyle(
                            color: BauDesign.brown,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.3,
                          ),
                        ),
                      ),
                      BauRoundButton(
                        icon: Icons.edit_outlined,
                        tooltip: l10n.msgModificaDati,
                        onTap: widget.onEdit,
                      ),
                    ],
                  ),
                  for (final r in _healthRows(dog))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 6, right: 9),
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Pal.blue,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: r.contains(': ')
                                        ? r.substring(0, r.indexOf(': ') + 2)
                                        : r,
                                  ),
                                  if (r.contains(': '))
                                    TextSpan(
                                      text: r.substring(r.indexOf(': ') + 2),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                ],
                              ),
                              style: BauDesign.body.copyWith(
                                fontSize: 14,
                                height: 1.45,
                                color: BauDesign.brown,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        SectionHeader(
          l10n.healthTools,
          subtitle: 'Codice di emergenza e spese',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LinkCard(
                icon: Icons.qr_code_2_outlined,
                title: 'QR di emergenza',
                subtitle: l10n.msgDatiEssenzialiDellAnimaleInUnCodice,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => QrScreen(dog: dog)),
                ),
              ),
              _LinkCard(
                icon: Icons.payments_outlined,
                title: l10n.msgSpese,
                subtitle: PremiumPurchases.instance.plusAccess
                    ? l10n.plusExpenseDescription
                    : l10n.msgTotaleSpeso,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ExpensesScreen(dog: dog)),
                ),
              ),
              ListenableBuilder(
                listenable: PremiumPurchases.instance,
                builder: (context, _) => PremiumPurchases.instance.plusAccess
                    ? _LinkCard(
                        icon: Icons.menu_book_outlined,
                        title: l10n.journalTitle,
                        subtitle: l10n.journalDescription,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlusJournalScreen(animalId: dog.id),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              ListenableBuilder(
                listenable: PremiumPurchases.instance,
                builder: (context, _) => PremiumPurchases.instance.plusAccess
                    ? _LinkCard(
                        icon: Icons.assignment_ind_outlined,
                        title: l10n.sitterTitle,
                        subtitle: l10n.sitterDescription,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                PlusPetSitterScreen(animalId: dog.id),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.msgProssimeAttivita,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.msgScadenzeDiVacciniEAntiparassitari,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 12),
              if (upcoming.isEmpty)
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const IconBadge(
                        Icons.event_available_outlined,
                        Pal.green,
                        size: 34,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.msgNessunaScadenzaInProgramma,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...upcoming
                    .take(5)
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ServiceCard(
                          color: Pal.of(e.type.name),
                          icon: typeIcon(e.type),
                          title: e.displayTitle,
                          subtitle:
                              '${e.type.singular} · ${fmtDate(e.nextDate!)}',
                          trailing: _DaysChip(e.nextDate!),
                        ),
                      ),
                    ),
              if (active.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  l10n.msgTerapieInCorso,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: 12),
                ...active.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ServiceCard(
                      color: Pal.of('therapy'),
                      icon: typeIcon(EntryType.therapy),
                      title: t.displayTitle,
                      subtitle:
                          '${t.dosage.isEmpty ? '' : '${t.dosage} · '}${l10n.msgFinoAl} ${t.endDate == null ? '—' : fmtDate(t.endDate!)}',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        NavyBand(
          title: l10n.msgCalendario,
          subtitle: 'Tocca un giorno per vedere i dettagli',
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  legacy.Material(
                    type: legacy.MaterialType.transparency,
                    child: TableCalendar<Object>(
                      locale: L10n.code == 'it' ? 'it_IT' : L10n.code,
                      firstDay: DateTime(2000),
                      lastDay: DateTime(2100),
                      focusedDay: _focused,
                      startingDayOfWeek: StartingDayOfWeek.monday,
                      headerStyle: const HeaderStyle(
                        formatButtonVisible: false,
                        titleCentered: true,
                      ),
                      selectedDayPredicate: (d) =>
                          _selected != null && isSameDay(d, _selected),
                      onDaySelected: (s, f) => setState(() {
                        _selected = s;
                        _focused = f;
                      }),
                      onPageChanged: (f) => _focused = f,
                      eventLoader: (d) => _eventsOn(d),
                      calendarStyle: const CalendarStyle(
                        todayDecoration: BoxDecoration(
                          color: Pal.blueLight,
                          shape: BoxShape.circle,
                        ),
                        selectedDecoration: BoxDecoration(
                          color: Pal.navy,
                          shape: BoxShape.circle,
                        ),
                      ),
                      calendarBuilders: CalendarBuilders(
                        markerBuilder: (_, day, events) {
                          if (events.isEmpty) return null;
                          return Positioned(
                            bottom: 4,
                            child: Row(
                              children: events
                                  .cast<({Entry e, String label})>()
                                  .take(3)
                                  .map(
                                    (ev) => Container(
                                      width: 6,
                                      height: 6,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Pal.of(ev.e.type.name),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  for (final ev in sel)
                    ListTile(
                      dense: true,
                      leading: TypeIcon(ev.e.type),
                      title: Text(ev.e.displayTitle),
                      subtitle: Text(tr(ev.label)),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _recordAction(
                    icon: Icons.edit_outlined,
                    label: l10n.editAnimalRecord,
                    color: Pal.action,
                    onPressed: widget.onEdit,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _recordAction(
                    icon: Icons.delete_outline,
                    label: l10n.deleteAnimalRecord,
                    color: Pal.red,
                    onPressed: widget.onDelete,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Pulsante Agent della barra in basso, uguale a quello della Home.
class _AgentBubble extends StatelessWidget {
  final VoidCallback onTap;
  const _AgentBubble({required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 9,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: Ink(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: BauPalette.of(context).actionGradient(
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff2e88da), Color(0xff0a54a3)],
            ),
          ),
          border: Border.all(color: const Color(0xffc9ebff), width: 2),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 60,
            height: 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      color: Colors.white,
                      size: 24,
                    ),
                    Positioned(
                      right: -5,
                      top: -3,
                      child: Icon(
                        Icons.auto_awesome,
                        color: Color(0xffffd447),
                        size: 10,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 1),
                Text(
                  'Agent',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: 'Baloo2',
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Foto dell'animale nell'header: riquadro arrotondato con badge del sesso
/// in alto a destra e matita per modificare i dati.
class _PetPhoto extends StatelessWidget {
  final Dog dog;
  final VoidCallback onTap;
  const _PetPhoto({required this.dog, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < 370 ? 96.0 : 112.0;
    final female = dog.sex == 'Femmina';
    final male = dog.sex == 'Maschio';
    final hasPhoto = dog.photoPath != null && appFileExists(dog.photoPath!);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: side,
        height: side,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: side,
              height: side,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19),
                child: Container(
                  color: Pal.tint,
                  child: !hasPhoto
                      ? Center(
                          child: Padding(
                            padding: EdgeInsets.all(side * .17),
                            child: Image.asset(
                              dog.type == AnimalType.cat
                                  ? 'assets/paw_cat.png'
                                  : 'assets/paw_dog.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : AppFileImage(
                          path: dog.photoPath!,
                          fit: BoxFit.cover,
                          width: side,
                          height: side,
                        ),
                ),
              ),
            ),
            if (female || male)
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: female
                        ? const Color(0xfff0708f)
                        : const Color(0xff5aa9e6),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: cardShadow,
                  ),
                  child: Icon(
                    female ? Icons.female : Icons.male,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            Positioned(
              right: -5,
              bottom: -5,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: cardShadow,
                ),
                child: const Icon(
                  Icons.edit_outlined,
                  color: Pal.blue,
                  size: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pulsante tondo crema per la barra superiore e per le matite.
class _LinkCard extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final VoidCallback onTap;
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => SurfaceCard(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(13),
    onTap: onTap,
    child: Row(
      children: [
        IconBadge(icon, Pal.blue, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(title),
                style: const TextStyle(
                  color: Pal.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tr(subtitle),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
        BauChevron(),
      ],
    ),
  );
}

class TypeIcon extends StatelessWidget {
  final EntryType type;
  const TypeIcon(this.type, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = Pal.of(type.name);
    return CircleAvatar(
      backgroundColor: c.withValues(alpha: .12),
      child: Icon(typeIcon(type), color: c, size: 22),
    );
  }
}

/// Card con bordo sinistro colorato, come le card dei servizi in TernaPlace.
class ServiceCard extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const ServiceCard({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      accent: color,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(icon, color, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Pal.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          trailing ?? (onTap != null ? BauChevron() : const SizedBox()),
        ],
      ),
    );
  }
}

class _DaysChip extends StatelessWidget {
  final DateTime date;
  const _DaysChip(this.date);
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = calendarDaysBetween(now, date);
    final color = days <= 14 ? Pal.orange : Pal.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        days == 0 ? l10n.msgOggi : l10n.dueInDays(days),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Salute

class _HealthPage extends StatelessWidget {
  final Dog dog;
  final ScrollController scroll;
  final double inset;
  final ValueChanged<String> onDogChanged;
  const _HealthPage({
    required this.onDogChanged,
    required this.dog,
    required this.scroll,
    required this.inset,
  });

  @override
  Widget build(BuildContext context) {
    final types = [
      EntryType.vaccine,
      EntryType.parasite,
      EntryType.deworming,
      EntryType.therapy,
      EntryType.visit,
      EntryType.surgery,
      if (dog.type == AnimalType.cat) EntryType.fivfelv,
    ];
    final desc = {
      EntryType.vaccine: 'Date di vaccinazione e richiami',
      EntryType.parasite: 'Ultimo antiparassitario e prossime scadenze',
      EntryType.deworming: 'Tipo, data e prossimo richiamo',
      EntryType.therapy: 'Terapie con farmaco, periodo e posologia',
      EntryType.visit: 'Visite veterinarie e farmaci',
      EntryType.surgery: 'Sterilizzazione e interventi chirurgici',
      EntryType.fivfelv: 'Test FIV/FeLV con data ed esito',
    };
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        _tabTop(
          inset,
          Icons.health_and_safety_outlined,
          l10n.msgSalute,
          subtitle: l10n.msgGestisciLeCureEIControlliDel,
        ),
        const SizedBox(height: 16),
        for (final t in types)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ServiceCard(
              color: Pal.of(t.name),
              icon: typeIcon(t),
              title: '${t.label} (${dog.of(t).length})',
              subtitle: tr(desc[t]!),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(
                    value: context.read<AppStore>(),
                    child: _HealthEntryScreen(
                      dogId: dog.id,
                      type: t,
                      subtitle: desc[t]!,
                      onDogChanged: onDogChanged,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HealthEntryScreen extends StatefulWidget {
  final String dogId;
  final EntryType type;
  final String subtitle;
  final ValueChanged<String> onDogChanged;
  const _HealthEntryScreen({
    required this.dogId,
    required this.type,
    required this.subtitle,
    required this.onDogChanged,
  });

  @override
  State<_HealthEntryScreen> createState() => _HealthEntryScreenState();
}

class _HealthEntryScreenState extends State<_HealthEntryScreen> {
  late String _dogId = widget.dogId;

  @override
  Widget build(BuildContext context) {
    final dog = context
        .watch<AppStore>()
        .dogs
        .where((d) => d.id == _dogId)
        .firstOrNull;
    if (dog == null) {
      return Scaffold(
        appBar: AppBar(leading: const Center(child: BauBackButton())),
      );
    }
    final inset = MediaQuery.paddingOf(context).top + kToolbarHeight;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const Center(child: BauBackButton()),
        titleSpacing: 0,
        title: Padding(
          padding: EdgeInsets.only(
            left:
                (_muffinGeometry(MediaQuery.sizeOf(context).width - 32, 0).m -
                        2)
                    .clamp(0.0, 104.0),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: _AnimalTitle(
              dog: dog,
              catsOnly: widget.type == EntryType.fivfelv,
              onChanged: (id) {
                setState(() => _dogId = id);
                widget.onDogChanged(id);
              },
            ),
          ),
        ),
        centerTitle: true,
      ),
      body: EntryList(
        key: ValueKey(dog.id),
        dog: dog,
        type: widget.type,
        inset: inset,
        healthSubtitle: widget.subtitle,
      ),
    );
  }
}

// ---------------------------------------------------------------- Liste

class EntryList extends StatefulWidget {
  final Dog dog;
  final EntryType type;
  final ScrollController? scroll;
  final double? inset;
  final String? healthSubtitle;
  const EntryList({
    super.key,
    required this.dog,
    required this.type,
    this.scroll,
    this.inset,
    this.healthSubtitle,
  });

  @override
  State<EntryList> createState() => _EntryListState();
}

class _EntryListState extends State<EntryList> {
  bool _selecting = false;
  final _sel = <String>{};

  Dog get dog => widget.dog;
  EntryType get type => widget.type;

  List<Entry> get _withFile => dog
      .of(type)
      .where((e) => e.attachments.any(appFileExists))
      .toList();

  void _exit() => setState(() {
    _selecting = false;
    _sel.clear();
  });

  Future<void> _share() async {
    final files = <XFile>[];
    for (final e in _withFile) {
      if (!_sel.contains(e.id)) continue;
      for (final path in e.attachments) {
        if (!appFileExists(path)) continue;
        if (kIsWeb) {
          final bytes = await readAppFileBytes(path);
          if (bytes != null) {
            files.add(XFile.fromData(bytes, name: appFileDisplayName(path)));
          }
        } else {
          files.add(XFile(path));
        }
      }
    }
    if (files.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        files: files,
        subject: l10n.analysisShareSubject(dog.displayName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = dog.of(type);
    final healthStyle = widget.healthSubtitle != null;
    final selectable = type == EntryType.analysis && _withFile.isNotEmpty;
    final Widget? selectHeader = _selecting
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => setState(() {
                  if (_sel.length == _withFile.length) {
                    _sel.clear();
                  } else {
                    _sel.addAll(_withFile.map((e) => e.id));
                  }
                }),
                child: Text(
                  _sel.length == _withFile.length
                      ? l10n.pdfSelectNone
                      : l10n.pdfSelectAll,
                ),
              ),
              TextButton(onPressed: _exit, child: Text(l10n.msgFine)),
            ],
          )
        : selectable
        ? TextButton.icon(
            onPressed: () => setState(() => _selecting = true),
            icon: const Icon(Icons.checklist),
            label: Text(l10n.msgSeleziona),
          )
        : null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _selecting
          ? FloatingActionButton.extended(
              heroTag: '${dog.id}share',
              onPressed: _sel.isEmpty ? null : _share,
              icon: const Icon(Icons.ios_share),
              label: Text(l10n.msgCondividiN('${_sel.length}')),
            )
          : type == EntryType.analysis
          ? _AnalysisFab(dog: dog)
          : FloatingActionButton(
              heroTag: '${dog.id}${type.name}',
              onPressed: () => showEntrySheet(context, dog, type),
              child: const Icon(Icons.add),
            ),
      body: ListView(
        controller: widget.scroll,
        padding: EdgeInsets.fromLTRB(
          16,
          widget.inset == null && !healthStyle ? 16 : 0,
          16,
          100,
        ),
        children: [
          if (healthStyle)
            _healthEntryTop(type, widget.healthSubtitle!, widget.inset!)
          else if (widget.inset != null)
            _tabTop(
              widget.inset!,
              type == EntryType.analysis
                  ? Icons.science_outlined
                  : Icons.monitor_weight_outlined,
              type.label,
              subtitle: (type == EntryType.analysis
                  ? l10n.msgEsamiEReferti
                  : l10n.msgControllaLAndamentoDelPeso),
              trailing: selectHeader,
            )
          else
            MuffinPerch(
              asset: 'assets/muffin_wizard_2.webp',
              message: (type == EntryType.analysis
                  ? l10n.msgQuiPuoiRegistrareEConsultareLeAnalisi
                  : l10n.msgQuiPuoiTenereTracciaDeiProgressiDel),
              child: BauPanel(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        type.label,
                        style: BauDesign.title.copyWith(fontSize: 22),
                      ),
                    ),
                    if (selectable && !_selecting)
                      TextButton.icon(
                        onPressed: () => setState(() => _selecting = true),
                        icon: const Icon(Icons.checklist),
                        label: Text(l10n.msgSeleziona),
                      ),
                    if (_selecting) ...[
                      TextButton(
                        onPressed: () => setState(() {
                          if (_sel.length == _withFile.length) {
                            _sel.clear();
                          } else {
                            _sel.addAll(_withFile.map((e) => e.id));
                          }
                        }),
                        child: Text(
                          _sel.length == _withFile.length
                              ? l10n.pdfSelectNone
                              : l10n.pdfSelectAll,
                        ),
                      ),
                      TextButton(onPressed: _exit, child: Text(l10n.msgFine)),
                    ],
                  ],
                ),
              ),
            ),
          SizedBox(height: healthStyle ? 16 : 12),
          if (type == EntryType.weight && items.length >= 2)
            _WeightChart(items: items),
          if (items.isEmpty && healthStyle)
            BauPanel(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                children: [
                  IconBadge(typeIcon(type), Pal.of(type.name), size: 52),
                  const SizedBox(height: 12),
                  Text(
                    l10n.msgNessunElemento,
                    textAlign: TextAlign.center,
                    style: BauDesign.title,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.msgToccaPerAggiungereLaPrimaVoceIn(
                      type.label.toLowerCase(),
                    ),
                    textAlign: TextAlign.center,
                    style: BauDesign.body.copyWith(fontSize: 14),
                  ),
                ],
              ),
            )
          else if (items.isEmpty)
            EmptyState(
              icon: typeIcon(type),
              title: l10n.msgNessunElemento,
              message: l10n.msgToccaPerAggiungereLaPrimaVoceIn(
                type.label.toLowerCase(),
              ),
            ),
          for (final e in items)
            Padding(
              padding: EdgeInsets.only(
                top: healthStyle && identical(e, items.first) ? 0 : 12,
              ),
              child: _selecting
                  ? Row(
                      children: [
                        if (_withFile.any((x) => x.id == e.id))
                          Checkbox(
                            value: _sel.contains(e.id),
                            onChanged: (v) => setState(
                              () => v == true
                                  ? _sel.add(e.id)
                                  : _sel.remove(e.id),
                            ),
                          )
                        else
                          const SizedBox(width: 48),
                        Expanded(
                          child: _EntryCard(dog: dog, entry: e),
                        ),
                      ],
                    )
                  : Dismissible(
                      key: ValueKey(e.id),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) =>
                          confirmDelete(context, 'Eliminare questo elemento?'),
                      onDismissed: (_) =>
                          context.read<AppStore>().deleteEntry(dog, e),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: Pal.red,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      child: _EntryCard(
                        dog: dog,
                        entry: e,
                        healthStyle: healthStyle,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _TherapyTracker extends StatelessWidget {
  final Dog dog;
  final Entry entry;
  const _TherapyTracker({required this.dog, required this.entry});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(entry.date.year, entry.date.month, entry.date.day);
    final started = !start.isAfter(today);
    final ended =
        entry.endDate != null &&
        DateTime(
          entry.endDate!.year,
          entry.endDate!.month,
          entry.endDate!.day,
        ).isBefore(today);
    final total = entry.totalDays;
    final done = entry.doneDays.length;
    final active = started && !ended;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (total != null && total > 0) ...[
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (done / total).clamp(0, 1).toDouble(),
                      minHeight: 6,
                      backgroundColor: Pal.tint,
                      color: Pal.green,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.msgNMGiorni('$done', '$total'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ] else
            Text(
              l10n.treatmentDays(done),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          if (active)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.msgSomministrataOggi),
              value: entry.doneOn(today),
              onChanged: (v) => context.read<AppStore>().setDone(
                dog,
                entry,
                today,
                v ?? false,
              ),
            ),
        ],
      ),
    );
  }
}

class _RenewEntryButton extends StatefulWidget {
  const _RenewEntryButton({super.key, required this.dog, required this.entry});
  final Dog dog;
  final Entry entry;

  @override
  State<_RenewEntryButton> createState() => _RenewEntryButtonState();
}

class _RenewEntryButtonState extends State<_RenewEntryButton> {
  bool _busy = false;

  Future<void> _renew() async {
    if (_busy || widget.entry.renewed) return;
    final store = context.read<AppStore>();
    final dog = widget.dog;
    final entry = widget.entry;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final months = entryRepeatMonths(entry);
    if (months == null) return;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.msgSomministrato),
          content: Text(
            l10n.healthRenewConfirm(
              entry.displayTitle,
              fmtDate(today),
              fmtDate(addMonths(today, months)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.msgAnnulla),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.msgConferma),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final next = await store.advanceEntry(dog, entry, administeredOn: today);
      if (!mounted || next == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.success,
          content: Text(l10n.msgProssimaDoseD(fmtDate(next))),
        ),
      );
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: TextButton.icon(
      style: _entryActionStyle(Pal.green),
      icon: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check_circle_outline, size: 18),
      label: Text(l10n.msgSomministrato),
      onPressed: _busy ? null : _renew,
    ),
  );
}

class _EntryCard extends StatelessWidget {
  final Dog dog;
  final Entry entry;
  final bool healthStyle;
  const _EntryCard({
    required this.dog,
    required this.entry,
    this.healthStyle = false,
  });

  String get _title {
    final e = entry;
    if (e.type == EntryType.weight) {
      return e.value == null
          ? '—'
          : RegionalFormats.current.weightText(e.value!);
    }
    return e.displayTitle;
  }

  String get _dates {
    final e = entry;
    if (e.type == EntryType.therapy) {
      return e.endDate == null
          ? l10n.therapyFrom(fmtDate(e.date))
          : l10n.therapyDateRange(fmtDate(e.date), fmtDate(e.endDate!));
    }
    return fmtDate(e.date);
  }

  Future<void> _openAttachment(BuildContext context) async {
    final files = entry.attachments;
    if (files.isEmpty) return;
    final p = files.length == 1
        ? files.first
        : await showModalBottomSheet<String>(
            context: context,
            builder: (ctx) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final file in files)
                    ListTile(
                      leading: Icon(
                        isImagePath(file) ? Icons.image : Icons.attach_file,
                      ),
                      title: Text(appFileDisplayName(file)),
                      onTap: () => Navigator.pop(ctx, file),
                    ),
                ],
              ),
            ),
          );
    if (p == null || !context.mounted) return;
    final isImg = isImagePath(p);
    if (isImg && appFileExists(p)) {
      showDialog(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(
                  child: AppFileImage(
                    path: p,
                    errorBuilder: (_, _, _) =>
                        Center(child: Text(l10n.msgAnteprimaNonDisponibile)),
                  ),
                ),
              ),
              if (isImagePath(p))
                TextButton.icon(
                  icon: const Icon(Icons.crop_rotate),
                  label: Text(l10n.msgModificaRuotaRitaglia),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final store = context.read<AppStore>();
                    final edited = await editAttachmentImage(
                      context,
                      p,
                      store.persistFileBytes,
                    );
                    if (edited == null) return;
                    if (entry.path == p) {
                      entry.path = edited;
                    } else {
                      final index = entry.extraPaths.indexOf(p);
                      if (index >= 0) entry.extraPaths[index] = edited;
                    }
                    await store.saveEntry(dog, entry);
                  },
                ),
            ],
          ),
        ),
      );
    } else if (!kIsWeb) {
      OpenFilex.open(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final color = Pal.of(e.type.name);
    return SurfaceCard(
      accent: color,
      padding: const EdgeInsets.fromLTRB(14, 13, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (healthStyle)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconBadge(typeIcon(e.type), color, size: 34),
                NavyBadge(e.type.singular),
                if (e.attachments.isNotEmpty)
                  const Icon(Icons.attach_file, size: 18),
                Text(
                  _dates,
                  style: BauDesign.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                NavyBadge(e.type.singular),
                const Spacer(),
                if (e.attachments.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Icon(Icons.attach_file, size: 18),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    _dates,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          InkWell(
            onTap: e.attachments.isNotEmpty
                ? () => _openAttachment(context)
                : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: healthStyle
                    ? BauPalette.of(context).surface(BauDesign.paper)
                    : BauPalette.of(context)
                          .surfaceTint(Pal.tint)
                          .withValues(alpha: .7),
                borderRadius: BorderRadius.circular(12),
                border: healthStyle
                    ? Border.all(
                        color: BauPalette.of(context).outline(Pal.line),
                      )
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    style: const TextStyle(
                      color: Pal.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: -.1,
                    ),
                  ),
                  if (e.kind.isNotEmpty)
                    Text(
                      l10n.msgTipoV(
                        e.type == EntryType.parasite
                            ? displayKnownValue(e.kind, parasiteKinds)
                            : e.kind,
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (e.dosage.isNotEmpty)
                    Text(
                      l10n.msgPosologiaV(e.dosage),
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (e.isAppointment)
                    Text(
                      l10n.msgVisitaProgrammata,
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (e.nextDate != null && !e.isAppointment)
                    Text(
                      l10n.msgProssimaD(fmtDate(e.nextDate!)),
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (e.cost != null)
                    Text(
                      l10n.msgCostoV(fmtCost(e)),
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (e.notes.isNotEmpty)
                    Text(e.notes, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ),
          if (e.type == EntryType.analysis && e.excludeFromPdf)
            Text(
              l10n.msgEsclusaDalPDF,
              style: const TextStyle(fontSize: 12, color: Pal.blue),
            ),
          if (e.renewed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.healthRenewed,
                style: const TextStyle(fontSize: 12, color: Pal.green),
              ),
            ),
          if (e.type == EntryType.therapy) _TherapyTracker(dog: dog, entry: e),
          // Wrap: se lo spazio non basta i pulsanti vanno a capo invece di uscire dal bordo.
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!e.renewed &&
                  const [
                    EntryType.vaccine,
                    EntryType.parasite,
                    EntryType.deworming,
                  ].contains(e.type) &&
                  entryRepeatMonths(e) != null)
                Flexible(
                  child: _RenewEntryButton(
                    key: ValueKey('renew-${e.id}'),
                    dog: dog,
                    entry: e,
                  ),
                ),
              if (e.nextDate != null)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TextButton.icon(
                      style: _entryActionStyle(),
                      icon: const Icon(
                        Icons.event_available_outlined,
                        size: 18,
                      ),
                      label: Text(l10n.msgCalendario),
                      onPressed: () async {
                        final ok = await addToSystemCalendar(
                          dog.displayName,
                          e,
                        );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            muffinToast(
                              kind: BauToastKind.error,
                              content: Text(
                                l10n.msgEventoNonAggiuntoAlCalendario,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextButton.icon(
                    style: _entryActionStyle(),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(l10n.msgModifica),
                    onPressed: () =>
                        showEntrySheet(context, dog, e.type, entry: e),
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextButton.icon(
                    style: _entryActionStyle(Pal.red),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(l10n.msgElimina),
                    onPressed: () async {
                      if (await confirmDelete(
                            context,
                            'Eliminare questo elemento?',
                          ) &&
                          context.mounted) {
                        context.read<AppStore>().deleteEntry(dog, e);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnalysisFab extends StatelessWidget {
  final Dog dog;
  const _AnalysisFab({required this.dog});

  Future<void> _add(BuildContext context, String source) async {
    final store = context.read<AppStore>();
    final picked = <({Uint8List bytes, String name})>[];
    if (source == 'camera') {
      final x = await ImagePicker().pickImage(source: ImageSource.camera);
      if (x != null) picked.add((bytes: await x.readAsBytes(), name: x.name));
    } else if (source == 'gallery') {
      for (final x in await ImagePicker().pickMultiImage()) {
        picked.add((bytes: await x.readAsBytes(), name: x.name));
      }
    } else if (source == 'file') {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );
      for (final f in files) {
        picked.add((bytes: await f.readAsBytes(), name: f.name));
      }
    }
    if (picked.isEmpty || !context.mounted) return;
    final saved = [
      for (final item in picked)
        await store.persistFileBytes(item.bytes, item.name),
    ];
    if (!context.mounted) return;
    showEntrySheet(
      context,
      dog,
      EntryType.analysis,
      attachment: saved.first,
      extraAttachments: saved.skip(1).toList(),
    );
  }

  /// Menu delle sorgenti: un FAB normale (solo "+") che apre un foglio con le opzioni.
  Future<void> _choose(BuildContext context) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.document_scanner_outlined),
              title: Text(l10n.msgScansionaConFotocamera),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: Text(l10n.msgImmagineDallaGalleria),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: Text(l10n.msgAllegaPDFFile),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: Text(l10n.msgSoloNote),
              onTap: () => Navigator.pop(ctx, 'manual'),
            ),
          ],
        ),
      ),
    );
    if (v == null || !context.mounted) return;
    if (v == 'manual') {
      showEntrySheet(context, dog, EntryType.analysis);
    } else {
      await _add(context, v);
    }
  }

  @override
  Widget build(BuildContext context) => FloatingActionButton(
    heroTag: '${dog.id}analysis',
    onPressed: () => _choose(context),
    child: const Icon(Icons.add),
  );
}

// ---------------------------------------------------------------- Grafico peso

class _WeightChart extends StatelessWidget {
  final List<Entry> items;
  const _WeightChart({required this.items});

  @override
  Widget build(BuildContext context) {
    final pts = items.reversed.toList();
    final spots = [
      for (final e in pts)
        FlSpot(e.date.millisecondsSinceEpoch.toDouble(), e.value ?? 0),
    ];
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final pad = ((maxY - minY) * .2).clamp(.5, double.infinity);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 12),
              child: Text(
                l10n.regionalWeightChart(RegionalFormats.current.weight.symbol),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: minY - pad,
                  maxY: maxY + pad,
                  gridData: const FlGridData(drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: spots.last.x == spots.first.x
                            ? 1
                            : (spots.last.x - spots.first.x) / 3,
                        getTitlesWidget: (v, meta) {
                          final d = DateTime.fromMillisecondsSinceEpoch(
                            v.toInt(),
                          );
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              l10n.localizedShortDate(d),
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      barWidth: 3,
                      color: Pal.blue,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Pal.blue.withValues(alpha: .12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Form inserimento

Future<void> showEntrySheet(
  BuildContext context,
  Dog? dog,
  EntryType type, {
  Entry? entry,
  String? attachment,
  List<String> extraAttachments = const [],
  bool forAll = false,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppStore>(),
      child: EntrySheet(
        dog: dog,
        type: type,
        entry: entry,
        attachment: attachment,
        extraAttachments: extraAttachments,
        forAll: forAll,
      ),
    ),
  );
}

class EntrySheet extends StatefulWidget {
  final Dog? dog;
  final EntryType type;
  final Entry? entry;
  final String? attachment;
  final List<String> extraAttachments;
  final bool forAll;
  const EntrySheet({
    super.key,
    this.dog,
    required this.type,
    this.entry,
    this.attachment,
    this.extraAttachments = const [],
    this.forAll = false,
  });
  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  bool _saving = false;
  Entry? _draft;
  late final _attachments = <String>[
    ...?widget.entry?.attachments,
    if (widget.attachment != null) widget.attachment!,
    ...widget.extraAttachments,
  ];
  late bool _exclude = widget.entry?.excludeFromPdf ?? false;
  late final _reminders = List<TherapyReminder>.of(
    widget.entry?.reminders ?? [const TherapyReminder()],
  );
  bool _picking = false;

  Future<void> _pickAttachments() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in [
              ('camera', Icons.camera_alt, 'Fotocamera'),
              ('gallery', Icons.photo_library, 'Galleria'),
              ('file', Icons.attach_file, 'File'),
            ])
              ListTile(
                leading: Icon(item.$2),
                title: Text(tr(item.$3)),
                onTap: () => Navigator.pop(ctx, item.$1),
              ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final store = context.read<AppStore>();
    setState(() => _picking = true);
    try {
      final picked = <({Uint8List bytes, String name})>[];
      if (source == 'camera') {
        final image = await ImagePicker().pickImage(source: ImageSource.camera);
        if (image != null) {
          picked.add((bytes: await image.readAsBytes(), name: image.name));
        }
      } else if (source == 'gallery') {
        for (final x in await ImagePicker().pickMultiImage()) {
          picked.add((bytes: await x.readAsBytes(), name: x.name));
        }
      } else {
        final files = await FilePicker.pickFiles();
        for (final f in files) {
          picked.add((bytes: await f.readAsBytes(), name: f.name));
        }
      }
      for (final item in picked) {
        final saved = await store.persistFileBytes(item.bytes, item.name);
        if (mounted) setState(() => _attachments.add(saved));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.msgImpossibileAllegareIlFile),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _editReminder(int? index) async {
    final old = index == null ? const TherapyReminder() : _reminders[index];
    final days = TextEditingController(text: '${old.everyDays}');
    var time = TimeOfDay(hour: old.hour, minute: old.minute);
    var submitted = false;
    final result = await showDialog<TherapyReminder>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(l10n.msgPromemoriaTerapia),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: days,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.msgRipetiOgniQuantiGiorni,
                ),
                onChanged: (_) => update(() {}),
              ),
              ListTile(
                title: Text(l10n.msgOrario),
                trailing: Text(time.format(ctx)),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: ctx,
                    initialTime: time,
                  );
                  if (picked != null && ctx.mounted) {
                    update(() => time = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.msgAnnulla),
            ),
            TextButton(
              onPressed:
                  (int.tryParse(days.text) ?? 0) < 1 ||
                      (int.tryParse(days.text) ?? 0) > 3650
                  ? null
                  : () {
                      if (submitted) return;
                      submitted = true;
                      Navigator.pop(
                        ctx,
                        TherapyReminder(
                          everyDays: int.parse(days.text),
                          hour: time.hour,
                          minute: time.minute,
                        ),
                      );
                    },
              child: Text(l10n.msgSalva),
            ),
          ],
        ),
      ),
    );
    disposeLater([days]);
    if (result != null && mounted) {
      setState(() {
        if (index == null) {
          _reminders.add(result);
        } else {
          _reminders[index] = result;
        }
      });
    }
  }

  static const _surgeryPresets = ['Sterilizzazione', 'Castrazione'];
  late String? _surgeryPreset =
      widget.entry?.titleIsPreset != false &&
          _surgeryPresets.contains(widget.entry?.title)
      ? widget.entry!.title
      : null;
  bool _pickedSurgeryPreset = false;
  late final _title = TextEditingController(
    text: widget.type == EntryType.surgery && _surgeryPreset != null
        ? tr(_surgeryPreset!)
        : widget.entry?.title,
  );
  String get _savedTitle {
    final text = _title.text.trim();
    final preset = _surgeryPreset;
    return widget.type == EntryType.surgery &&
            preset != null &&
            text == tr(preset)
        ? preset
        : text;
  }

  bool? get _savedTitleIsPreset {
    final preset = _surgeryPreset;
    if (widget.type == EntryType.surgery &&
        preset != null &&
        _title.text.trim() == tr(preset)) {
      return _pickedSurgeryPreset ? true : widget.entry?.titleIsPreset;
    }
    if (widget.entry != null && _savedTitle == widget.entry!.title) {
      return widget.entry!.titleIsPreset;
    }
    return false;
  }

  late final _notes = TextEditingController(text: widget.entry?.notes);
  late final _dosage = TextEditingController(text: widget.entry?.dosage);
  final _mgKg = TextEditingController();
  final _mgMl = TextEditingController();
  late final _formats = RegionalFormats.current;
  late final _currency = _formats.currency;
  late final _initialCost = widget.entry?.cost == null
      ? ''
      : _formats.number(widget.entry!.cost!, decimals: 8);
  late final _initialWeight = widget.entry?.value == null
      ? ''
      : _formats.number(widget.entry!.value!, decimals: 8);
  late final _cost = TextEditingController(text: _initialCost);
  late final _value = TextEditingController(text: _initialWeight);
  late String _kind = widget.entry?.kind ?? '';
  late bool _nextCleared =
      widget.entry?.nextDateExplicit == true && widget.entry?.nextDate == null;
  late int? _repeat =
      widget.entry?.repeatMonths ??
      (widget.entry == null
          ? switch (widget.type) {
              EntryType.vaccine => 12,
              EntryType.deworming => 3,
              _ => null,
            }
          : null);
  late DateTime _date = widget.entry?.date ?? DateTime.now();
  late bool _scheduledVisit = widget.entry?.isAppointment ?? _future;
  bool _visitStatusChanged = false;
  late DateTime? _end = widget.entry?.endDate;
  late bool _all = widget.forAll;
  late DateTime? _next = widget.entry != null
      ? (widget.entry!.isAppointment ? null : widget.entry!.nextDate)
      : switch (widget.type) {
          EntryType.vaccine => addOneYear(_date),
          EntryType.deworming => addMonths(_date, 3),
          _ => null,
        };

  bool get _future => calendarDaysBetween(DateTime.now(), _date) >= 0;

  bool get _appointment =>
      widget.type == EntryType.visit && (_futureDate || _scheduledVisit);

  bool get _futureDate => calendarDaysBetween(DateTime.now(), _date) > 0;

  bool get _hasNext =>
      widget.entry?.renewed != true &&
      (widget.type == EntryType.vaccine ||
          widget.type == EntryType.parasite ||
          widget.type == EntryType.deworming ||
          widget.type == EntryType.visit);

  /// Peso più recente del cane, base per il calcolo della dose.
  double? get _dogWeight {
    final list =
        (widget.dog?.entries ?? const <Entry>[])
            .where(
              (e) =>
                  e.type == EntryType.weight &&
                  e.value != null &&
                  e.value!.isFinite &&
                  e.value! > 0,
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return list.isEmpty ? null : list.first.value;
  }

  /// Dose in mg dalla unità di peso scelta; volume dalla concentrazione scelta.
  String _dosePreview() {
    final w = _dogWeight;
    final perKg = finiteNumber(_mgKg.text.replaceAll(',', '.'));
    final conc = finiteNumber(_mgMl.text.replaceAll(',', '.'));
    if (w == null || perKg == null || perKg <= 0) return '';
    final mg = perKg * w;
    if (!mg.isFinite || mg <= 0) return '';
    String format(double value) => value
        .toStringAsPrecision(8)
        .replaceFirst(RegExp(r'\.0+(?=e|$)'), '')
        .replaceAllMapped(RegExp(r'(\.\d*?[1-9])0+(?=e|$)'), (m) => m[1]!)
        .replaceAll('.', L10n.code == 'en' ? '.' : ',');
    final mgTxt = format(mg);
    if (_mgMl.text.trim().isNotEmpty) {
      if (conc == null || conc <= 0) return '';
      final volume = mg / conc;
      if (!volume.isFinite || volume <= 0) return '';
      return '$mgTxt mg (${format(volume)} ${_formats.volume.symbol})';
    }
    return '$mgTxt mg';
  }

  String get _titleLabel => switch (widget.type) {
    EntryType.vaccine => 'Vaccino',
    EntryType.parasite => 'Prodotto antiparassitario',
    EntryType.deworming => 'Tipo di sverminazione (es. Vermifugo)',
    EntryType.analysis => 'Tipo di analisi',
    EntryType.therapy => 'Farmaco',
    EntryType.surgery => 'Tipologia (es. Sterilizzazione)',
    EntryType.fivfelv => 'Esito (es. Positivo / Negativo)',
    _ => 'Motivo / farmaco',
  };

  Future<void> _save() async {
    if (_saving || _picking) return;
    double? v;
    if (widget.type == EntryType.weight) {
      v = finiteNumber(_value.text.replaceAll(',', '.'));
      if (v == null || v <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.warning,
            content: Text(l10n.msgInserisciUnPesoValido),
          ),
        );
        return;
      }
      v = _value.text.trim() == _initialWeight && widget.entry?.value != null
          ? widget.entry!.value
          : v;
      if (v == null || !v.isFinite || v <= 0) return;
    }
    final cost = _cost.text.trim() == _initialCost && widget.entry?.cost != null
        ? widget.entry!.cost
        : finiteNumber(_cost.text.replaceAll(',', '.'));
    if (widget.type != EntryType.weight &&
        _cost.text.trim().isNotEmpty &&
        (cost == null || cost < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.warning,
          content: Text(l10n.msgInserisciUnCostoValido),
        ),
      );
      return;
    }
    if (widget.type == EntryType.therapy && _dosage.text.trim().isEmpty) {
      final calc = _dosePreview();
      if (calc.isNotEmpty) {
        _dosage.text =
            '$calc (${_mgKg.text.trim()} mg/${_formats.weight.symbol})';
      }
    }
    if (widget.type == EntryType.therapy) {
      if (_title.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.warning,
            content: Text(l10n.msgInserisciIlFarmaco),
          ),
        );
        return;
      }
      if (_end != null &&
          Entry.dayKey(_end!).compareTo(Entry.dayKey(_date)) < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.warning,
            content: Text(l10n.msgLaDataDiFinePrecedeQuellaDi),
          ),
        );
        return;
      }
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final store = context.read<AppStore>();
      final e =
          widget.entry ??
          (_draft ??= Entry(
            id: store.newId(),
            type: widget.type,
            date: _date,
            path: widget.attachment,
          ));
      final titleIsPreset = _savedTitleIsPreset;
      e
        ..date = _date
        ..title = _savedTitle
        ..titleIsPreset = titleIsPreset
        ..value = v
        ..nextDate = _appointment ? _date : (_hasNext ? _next : null)
        ..nextDateExplicit = _hasNext && (_next != null || _nextCleared)
        ..repeatMonths = _repeat
        ..endDate = widget.type == EntryType.therapy ? _end : null
        ..dosage = widget.type == EntryType.therapy ? _dosage.text.trim() : ''
        ..kind = widget.type == EntryType.parasite ? _kind : ''
        ..cost = widget.type == EntryType.weight ? null : cost
        ..notes = _notes.text.trim()
        ..path = _attachments.firstOrNull
        ..extraPaths = _attachments.skip(1).toList()
        ..excludeFromPdf = widget.type == EntryType.analysis && _exclude
        ..reminders = widget.type == EntryType.therapy
            ? List.of(_reminders)
            : [];
      if (_all && widget.entry == null) {
        await store.saveEntryForAll(e);
      } else {
        await store.saveEntry(widget.dog!, e);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        showSaveError(context, error);
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _notes,
      _dosage,
      _mgKg,
      _mgMl,
      _cost,
      _value,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final multi = context.watch<AppStore>().dogs.length > 1;
    return PopScope(
      canPop: !_saving,
      child: AbsorbPointer(
        absorbing: _saving,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(
                        '${widget.entry == null ? l10n.msgNuovo : l10n.msgModifica}: ${t.singular}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (t == EntryType.parasite &&
                    widget.dog?.type == AnimalType.cat) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Pal.warnBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Pal.orange.withValues(alpha: .35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 20,
                          color: Pal.warn,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.msgAttenzioneMoltiAntiparassitariPerCaniContengonoPermetrina,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: Pal.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (t == EntryType.parasite && widget.entry == null && multi)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.msgApplicaATuttiGliAnimali),
                    value: _all,
                    onChanged: widget.forAll
                        ? null
                        : (v) => setState(() => _all = v),
                  ),
                if (t == EntryType.parasite) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.msgTipo,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 0,
                      children: [
                        for (final k in parasiteKinds)
                          ChoiceChip(
                            label: Text(
                              tr(k),
                              style: const TextStyle(color: Pal.navy),
                            ),
                            selected: _kind == k,
                            onSelected: (s) => setState(() {
                              _kind = s ? k : '';
                              if (s && widget.entry == null) {
                                _repeat = defaultRepeatMonths(k);
                                _next = addMonths(_date, _repeat!);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (t == EntryType.weight)
                  TextField(
                    controller: _value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _formats.weightLabel,
                    ),
                  )
                else
                  TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: tr(_titleLabel),
                      suffixIcon: MicButton(controller: _title),
                    ),
                  ),
                if (t == EntryType.surgery) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final k in _surgeryPresets)
                          ActionChip(
                            label: Text(
                              tr(k),
                              style: const TextStyle(color: Pal.navy),
                            ),
                            onPressed: () => setState(() {
                              _surgeryPreset = k;
                              _pickedSurgeryPreset = true;
                              _title.text = tr(k);
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
                if (t == EntryType.therapy) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _dosage,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.msgPosologiaEs1CompressaOgni12Ore,
                      suffixIcon: MicButton(controller: _dosage),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stack =
                          constraints.maxWidth < 340 &&
                          (_formats.volume != VolumeUnit.ml ||
                              MediaQuery.textScalerOf(context).scale(14) > 18);
                      Widget input(
                        TextEditingController controller,
                        String label,
                      ) => TextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(labelText: label),
                      );
                      final rate = input(_mgKg, _formats.dosageRateLabel);
                      final concentration = input(
                        _mgMl,
                        _formats.concentrationLabel,
                      );
                      return stack
                          ? Column(
                              children: [
                                rate,
                                const SizedBox(height: 10),
                                concentration,
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: rate),
                                const SizedBox(width: 10),
                                Expanded(child: concentration),
                              ],
                            );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l10n.regionalDoseUnitsHint,
                      style: BauDesign.body.copyWith(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calculate_outlined,
                        size: 18,
                        color: Pal.blue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _dogWeight == null
                              ? l10n.msgServeUnPesoDellAnimalePerCalcolare
                              : _dosePreview().isEmpty
                              ? l10n.regionalDoseHint(
                                  _formats.weightText(_dogWeight!),
                                  'mg/${_formats.weight.symbol}',
                                )
                              : l10n.regionalDoseWeight(
                                  _dosePreview(),
                                  _formats.weightText(_dogWeight!),
                                ),
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      if (_dosePreview().isNotEmpty)
                        TextButton(
                          onPressed: () => setState(
                            () => _dosage.text =
                                '${_dosePreview()} (${_mgKg.text.trim()} mg/${_formats.weight.symbol})',
                          ),
                          child: Text(l10n.msgUsa),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                DateField(
                  label: t == EntryType.therapy ? 'Dal' : 'Data',
                  value: _date,
                  lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                  onChanged: (d) => setState(() {
                    _date = d;
                    if (t == EntryType.visit &&
                        widget.entry == null &&
                        !_visitStatusChanged) {
                      _scheduledVisit = _future;
                    }
                    if (_repeat != null) _next = addMonths(d, _repeat!);
                  }),
                ),
                if (t == EntryType.therapy) ...[
                  const SizedBox(height: 12),
                  DateField(
                    label: l10n.msgAlOpzionale,
                    value: _end,
                    onChanged: (d) => setState(() => _end = d),
                    onClear: () => setState(() => _end = null),
                  ),
                ],
                if (t == EntryType.visit && !_futureDate)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.msgVisitaProgrammata),
                    value: _scheduledVisit,
                    onChanged: (v) => setState(() {
                      _scheduledVisit = v;
                      _visitStatusChanged = true;
                    }),
                  ),
                if (_appointment) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_available_outlined,
                        color: Pal.cyan,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.msgVisitaProgrammataSaraNelCalendarioConPromemoria,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (_hasNext) ...[
                  const SizedBox(height: 12),
                  DateField(
                    label: t == EntryType.vaccine
                        ? 'Prossima vaccinazione'
                        : t == EntryType.deworming
                        ? 'Richiamo (opzionale)'
                        : 'Prossima scadenza (opzionale)',
                    value: _next,
                    onChanged: (d) => setState(() {
                      _next = d;
                      _nextCleared = false;
                      _repeat = null;
                    }),
                    onClear: () => setState(() {
                      _next = null;
                      _nextCleared = true;
                      _repeat = null;
                    }),
                  ),
                  if (t == EntryType.parasite || t == EntryType.deworming) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.msgRipetiTra,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          for (final m in const [1, 3, 6, 12])
                            ChoiceChip(
                              label: Text(
                                m == 12 ? l10n.msg1Anno : l10n.ageMonths(m),
                                style: const TextStyle(color: Pal.navy),
                              ),
                              selected: _repeat == m,
                              onSelected: (s) => setState(() {
                                _repeat = s ? m : null;
                                if (s) {
                                  _next = addMonths(_date, m);
                                  _nextCleared = false;
                                }
                              }),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (t != EntryType.weight) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _cost,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.regionalCostLabel(
                        _currency == 'EUR' ? '€' : _currency,
                      ),
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.msgNote,
                    suffixIcon: MicButton(controller: _notes),
                  ),
                ),
                if (t == EntryType.analysis)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.msgEscludiQuestaAnalisiDalPDF),
                    subtitle: Text(l10n.msgNonIncludeLaVoceNeISuoi),
                    value: _exclude,
                    onChanged: (v) => setState(() => _exclude = v ?? false),
                  ),
                if (t == EntryType.therapy) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.msgPromemoria,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  for (var i = 0; i < _reminders.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.notifications_active_outlined),
                      title: Text(
                        '${l10n.repeatEveryDays(_reminders[i].everyDays)} · ${TimeOfDay(hour: _reminders[i].hour, minute: _reminders[i].minute).format(context)}',
                      ),
                      onTap: () => _editReminder(i),
                      trailing: IconButton(
                        tooltip: l10n.msgEliminaPromemoria,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => setState(() => _reminders.removeAt(i)),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _editReminder(null),
                    icon: const Icon(Icons.add_alarm),
                    label: Text(l10n.msgAggiungiPromemoria),
                  ),
                  Text(
                    tr(
                      _end != null &&
                              Entry.dayKey(_end!)
                                      .compareTo(Entry.dayKey(DateTime.now())) <
                                  0
                          ? l10n.msgTerapiaConclusaIPromemoriaSonoDisattivati
                          : l10n.msgIPromemoriaTerminanoAutomaticamenteAllaDataDi,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                for (final path in _attachments)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      isImagePath(path) ? Icons.image : Icons.attach_file,
                    ),
                    title: Text(
                      appFileDisplayName(path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isImagePath(path) && appFileExists(path))
                          IconButton(
                            tooltip: l10n.msgModificaImmagineRuotaRitaglia,
                            icon: const Icon(Icons.crop_rotate),
                            onPressed: () async {
                              final store = context.read<AppStore>();
                              final edited = await editAttachmentImage(
                                context,
                                path,
                                store.persistFileBytes,
                              );
                              if (edited != null && mounted) {
                                final index = _attachments.indexOf(path);
                                if (index >= 0) {
                                  setState(() => _attachments[index] = edited);
                                }
                              }
                            },
                          ),
                        IconButton(
                          tooltip: l10n.msgRimuoviAllegato,
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => _attachments.remove(path)),
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _picking ? null : _pickAttachments,
                  icon: const Icon(Icons.attach_file),
                  label: Text(l10n.msgAggiungiAllegati),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _picking || _saving ? null : _save,
                    child: BauSavingLabel(
                      saving: _saving,
                      label: l10n.msgSalva,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> openWidgetTherapies(BuildContext context, String dogId) =>
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _HealthEntryScreen(
          dogId: dogId,
          type: EntryType.therapy,
          subtitle: l10n.msgTerapie,
          onDogChanged: (_) {},
        ),
      ),
    );
