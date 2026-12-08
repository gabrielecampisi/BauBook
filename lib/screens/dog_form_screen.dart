import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../dictation.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import 'image_editor_screen.dart';
import '../l10n.dart';

/// Scanner barcode a schermo intero: restituisce il valore letto.
class BarcodeScanPage extends StatefulWidget {
  const BarcodeScanPage({super.key});
  @override
  State<BarcodeScanPage> createState() => _BarcodeScanPageState();
}

class _BarcodeScanPageState extends State<BarcodeScanPage> {
  bool _done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Scansiona microchip'))),
    body: Stack(
      children: [
        MobileScanner(
          onDetect: (capture) {
            final v = capture.barcodes
                .map((b) => b.rawValue)
                .whereType<String>()
                .firstOrNull;
            if (v != null && !_done) {
              _done = true;
              Navigator.pop(context, v);
            }
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              tr('Inquadra il codice del microchip'),
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ),
      ],
    ),
  );
}

class DogFormScreen extends StatefulWidget {
  final Dog? dog;
  const DogFormScreen({super.key, this.dog});
  @override
  State<DogFormScreen> createState() => _DogFormScreenState();
}

class _DogFormScreenState extends State<DogFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.dog?.name);
  late final _breed = TextEditingController(text: widget.dog?.breed);
  late final _chip = TextEditingController(text: widget.dog?.microchip);
  late AnimalType _type = widget.dog?.type ?? AnimalType.dog;

  /// Ultimo animale della stessa specie: proprietario e veterinario si ereditano
  /// dal libretto più recente di cane o di gatto.
  Dog? get _prev {
    final s = context.read<AppStore>().dogs;
    final same = s.where((d) => d.type == _type).toList();
    final pool = same.isNotEmpty ? same : s;
    return pool.isEmpty ? null : pool.last;
  }

  String _pre(String? own, String Function(Dog) f, String field) {
    if (own != null) return own;
    if (widget.dog != null) return '';
    if (_prev != null) return f(_prev!);
    final store = context.read<AppStore>();
    switch (field) {
      case 'ownerName':
        return store.defaultOwnerName;
      case 'ownerPhone':
        return store.defaultOwnerPhone;
      case 'vetName':
        return store.defaultVetName;
      case 'vetPhone':
        return store.defaultVetPhone;
      case 'vetMobile':
        return store.defaultVetMobile;
    }
    return '';
  }

  late final _vet = TextEditingController(
    text: _pre(widget.dog?.vetName, (d) => d.vetName, 'vetName'),
  );
  late final _vetPhone = TextEditingController(
    text: _pre(widget.dog?.vetPhone, (d) => d.vetPhone, 'vetPhone'),
  );
  late final _vetMobile = TextEditingController(
    text: _pre(widget.dog?.vetMobile, (d) => d.vetMobile, 'vetMobile'),
  );
  late final _owner = TextEditingController(
    text: _pre(widget.dog?.ownerName, (d) => d.ownerName, 'ownerName'),
  );
  late final _ownerPhone = TextEditingController(
    text: _pre(widget.dog?.ownerPhone, (d) => d.ownerPhone, 'ownerPhone'),
  );
  late DateTime? _birth = widget.dog?.birthDate;
  late final _coat = TextEditingController(text: widget.dog?.coat);
  late final _tattoo = TextEditingController(text: widget.dog?.tattoo);
  late final _allergies = TextEditingController(text: widget.dog?.allergies);
  late final _conditions = TextEditingController(text: widget.dog?.conditions);

  late String _sex = widget.dog?.sex ?? '';
  late bool _neutered = widget.dog?.neutered ?? false;
  late String _blood = widget.dog?.bloodType ?? '';
  late DateTime? _chipDate = widget.dog?.chipDate;
  late DateTime? _registryDate = widget.dog?.registryDate;
  String? _photo;

  @override
  void initState() {
    super.initState();
    _photo = widget.dog?.photoPath;
  }

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
    );
    if (x == null || !mounted) return;
    final saved = await context.read<AppStore>().persistFile(x.path);
    if (!mounted) return;
    // Editor con riquadro quadrato fisso: si sposta e si ingrandisce la foto.
    await editImage(context, saved, square: true);
    if (mounted) setState(() => _photo = saved);
  }

  Future<void> _adjustPhoto() async {
    final p = _photo;
    if (p == null) return;
    await editImage(context, p, square: true);
    if (mounted) setState(() {});
  }

  Future<void> _scan() async {
    final v = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScanPage()),
    );
    if (v != null) setState(() => _chip.text = v);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_birth == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Inserisci la data di nascita'))),
      );
      return;
    }
    final store = context.read<AppStore>();
    final dog =
        widget.dog ??
        Dog(
          id: store.newId(),
          name: '',
          breed: '',
          microchip: '',
          birthDate: _birth!,
        );
    dog
      ..type = _type
      ..name = _name.text.trim()
      ..breed = _breed.text.trim()
      ..microchip = _chip.text.trim()
      ..birthDate = _birth!
      ..photoPath = _photo
      ..vetName = _vet.text.trim()
      ..vetPhone = _vetPhone.text.trim()
      ..vetMobile = _vetMobile.text.trim()
      ..sex = _sex
      ..neutered = _neutered
      ..coat = _coat.text.trim()
      ..tattoo = _tattoo.text.trim()
      ..bloodType = _blood
      ..allergies = _allergies.text.trim()
      ..conditions = _conditions.text.trim()
      ..chipDate = _chipDate
      ..registryDate = _registryDate
      ..ownerName = _owner.text.trim()
      ..ownerPhone = _ownerPhone.text.trim();
    await store.saveDog(dog);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.dog != null;
    final title = editing
        ? trp('Modifica {a}', {'a': _type.one})
        : trp('Inserimento {a}', {'a': _type.one});
    return Theme(
      data: _screenTheme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: BauDesign.sky,
        body: Stack(
          children: [
            const Positioned.fill(child: BauBackdrop()),
            SafeArea(
              bottom: false,
              child: DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  color: BauDesign.brown,
                  height: 1.2,
                ),
                child: LayoutBuilder(
                  builder: (context, page) {
                    final pad = page.maxWidth >= 700 ? 24.0 : 10.0;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Form(
                          key: _form,
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(pad, 8, pad, 20),
                            children: [
                              _TopBar(
                                title: title,
                                cat: _type == AnimalType.cat,
                              ),
                              const SizedBox(height: 14),
                              _MuffinIntro(
                                panel: _anagraficaPanel(),
                                message: tr(
                                  'Inserisci i dati del tuo amico a 4 zampe. Potrai modificarli in qualsiasi momento.',
                                ),
                              ),
                              _sanitaryPanel(),
                              _contactsPanel(),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: _saveButton(),
        ),
      ),
    );
  }

  Widget _saveButton() => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: _save,
      child: Ink(
        decoration: BoxDecoration(
          gradient: Pal.gradient,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BauDesign.shadow],
        ),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tr('Salva'),
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.check_rounded, color: Colors.white, size: 28),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _anagraficaPanel() {
    final typePicker = SegmentedButton<AnimalType>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: AnimalType.dog,
          label: Text(tr('Cane')),
          icon: Image.asset('assets/paw_dog.png', width: 20, height: 20),
        ),
        ButtonSegment(
          value: AnimalType.cat,
          label: Text(tr('Gatto')),
          icon: Image.asset('assets/paw_cat.png', width: 20, height: 20),
        ),
      ],
      selected: {_type},
      onSelectionChanged: (s) => setState(() {
        _type = s.first;
        // Un gruppo sanguigno da cane non vale per un gatto.
        if (!bloodTypesFor(_type).contains(_blood)) _blood = '';
      }),
    );
    final nameField = TextFormField(
      controller: _name,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: tr('Nome'),
        prefixIcon: Icon(Icons.pets),
      ),
      validator: (v) => v == null || v.trim().isEmpty ? 'Obbligatorio' : null,
    );
    return FormSection(
      'Anagrafica',
      subtitle: 'Tipo di animale, nome, razza, microchip e date ufficiali',
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final photo = _PhotoPicker(
              photo: _photo,
              onTap: _pickPhoto,
              onAdjust: _photo == null ? null : _adjustPhoto,
              onClear: _photo == null
                  ? null
                  : () => setState(() => _photo = null),
            );
            if (box.maxWidth < 320) {
              return Column(
                children: [
                  photo,
                  const SizedBox(height: 14),
                  nameField,
                  const SizedBox(height: 14),
                  typePicker,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                photo,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      nameField,
                      const SizedBox(height: 14),
                      typePicker,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        TextFormField(
          controller: _breed,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: tr('Razza'),
            prefixIcon: Icon(Icons.category_outlined),
          ),
        ),
        TextFormField(
          controller: _chip,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: tr('Numero microchip'),
            prefixIcon: const Icon(Icons.memory),
            suffixIcon: IconButton(
              tooltip: tr('Scansiona barcode'),
              icon: const Icon(Icons.qr_code_scanner, color: Pal.cyan),
              onPressed: _scan,
            ),
          ),
        ),
        DateField(
          label: 'Data applicazione microchip (opzionale)',
          value: _chipDate,
          lastDate: DateTime.now(),
          onChanged: (d) => setState(() => _chipDate = d),
          onClear: () => setState(() => _chipDate = null),
        ),
        DateField(
          label: _type == AnimalType.cat
              ? tr('Iscrizione anagrafe felina (opzionale)')
              : 'Iscrizione anagrafe canina (opzionale)',
          value: _registryDate,
          lastDate: DateTime.now(),
          onChanged: (d) => setState(() => _registryDate = d),
          onClear: () => setState(() => _registryDate = null),
        ),
        DateField(
          label: 'Data di nascita',
          value: _birth,
          lastDate: DateTime.now(),
          onChanged: (d) => setState(() => _birth = d),
        ),
      ],
    );
  }

  Widget _sanitaryPanel() => FormSection(
    'Dati sanitari',
    subtitle: 'Sesso, mantello, allergie e patologie',
    children: [
      SegmentedButton<String>(
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: 'Maschio',
            label: Text(tr('Maschio')),
            icon: const Icon(Icons.male),
          ),
          ButtonSegment(
            value: 'Femmina',
            label: Text(tr('Femmina')),
            icon: const Icon(Icons.female),
          ),
        ],
        selected: {if (_sex.isNotEmpty) _sex},
        onSelectionChanged: (s) =>
            setState(() => _sex = s.isEmpty ? '' : s.first),
      ),
      Material(
        color: Colors.transparent,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            _sex == 'Femmina' ? 'Sterilizzata' : 'Sterilizzato / castrato',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          value: _neutered,
          onChanged: (v) => setState(() => _neutered = v),
        ),
      ),
      TextFormField(
        controller: _coat,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('Colore del mantello e segni particolari'),
          prefixIcon: const Icon(Icons.palette_outlined),
          suffixIcon: MicButton(controller: _coat),
        ),
      ),
      TextFormField(
        controller: _tattoo,
        decoration: InputDecoration(
          labelText: tr('Tatuaggio (opzionale)'),
          prefixIcon: const Icon(Icons.edit_outlined),
        ),
      ),
      DropdownButtonFormField<String>(
        key: ValueKey('blood_${_type.name}'),
        initialValue: _blood.isEmpty ? null : _blood,
        decoration: InputDecoration(
          labelText: tr('Gruppo sanguigno'),
          prefixIcon: const Icon(Icons.bloodtype_outlined),
        ),
        items: [
          for (final b in bloodTypesFor(_type))
            DropdownMenuItem(value: b, child: Text(b)),
        ],
        onChanged: (v) => setState(() => _blood = v ?? ''),
      ),
      TextFormField(
        controller: _allergies,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('Allergie'),
          prefixIcon: const Icon(Icons.warning_amber_outlined),
          suffixIcon: MicButton(controller: _allergies),
        ),
      ),
      TextFormField(
        controller: _conditions,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('Patologie croniche'),
          prefixIcon: const Icon(Icons.monitor_heart_outlined),
          suffixIcon: MicButton(controller: _conditions),
        ),
      ),
    ],
  );

  Widget _contactsPanel() => FormSection(
    'Contatti',
    subtitle: 'Proprietario e veterinario di fiducia',
    children: [
      TextFormField(
        controller: _owner,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: tr('Proprietario'),
          prefixIcon: Icon(Icons.person_outline),
        ),
      ),
      TextFormField(
        controller: _ownerPhone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: tr('Telefono proprietario'),
          prefixIcon: const Icon(Icons.phone_android_outlined),
        ),
      ),
      TextFormField(
        controller: _vet,
        decoration: InputDecoration(
          labelText: tr('Veterinario (opzionale)'),
          prefixIcon: const Icon(Icons.local_hospital_outlined),
        ),
      ),
      TextFormField(
        controller: _vetPhone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: tr('Telefono veterinario (fisso)'),
          prefixIcon: const Icon(Icons.phone_outlined),
        ),
      ),
      TextFormField(
        controller: _vetMobile,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: tr('Telefono veterinario (mobile/WhatsApp)'),
          prefixIcon: const Icon(Icons.phone_android_outlined),
        ),
      ),
    ],
  );
}

/// Tema locale della pagina: campi bianchi con bordo sabbia e controlli
/// arrotondati, come nel template approvato. Non tocca il tema globale.
ThemeData _screenTheme(ThemeData base) {
  OutlineInputBorder line(Color color, [double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  const brown = BauDesign.brown;
  return base.copyWith(
    scaffoldBackgroundColor: BauDesign.sky,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xfffffdf6),
      isDense: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 14,
        color: brown.withValues(alpha: .45),
      ),
      labelStyle: TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: brown.withValues(alpha: .72),
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: Color(0xffb3742f),
      ),
      prefixIconColor: const Color(0xffb3742f),
      suffixIconColor: BauDesign.action,
      border: line(const Color(0xffd0985e)),
      enabledBorder: line(const Color(0xffd0985e)),
      disabledBorder: line(const Color(0xffe5d3b4)),
      focusedBorder: line(BauDesign.action, 1.8),
      errorBorder: line(Pal.red, 1.2),
      focusedErrorBorder: line(Pal.red, 1.6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Color(0xfff6e2ba)
              : const Color(0xfffffdf6),
        ),
        foregroundColor: const WidgetStatePropertyAll(BauDesign.brown),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Baloo2',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0xffd0985e), width: 1.4),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BauDesign.brown,
        side: const BorderSide(color: Color(0xffd0985e), width: 1.6),
        minimumSize: const Size(0, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Baloo2',
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

/// Barra superiore: indietro a sinistra e titolo "a pillola" al centro.
class _TopBar extends StatelessWidget {
  final String title;
  final bool cat;
  const _TopBar({required this.title, required this.cat});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => Navigator.maybePop(context),
              child: Ink(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: BauDesign.shell,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BauDesign.shadow],
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: BauDesign.action,
                  size: 26,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 58),
          child: _TitlePill(title: title, cat: cat),
        ),
      ],
    ),
  );
}

class _TitlePill extends StatelessWidget {
  final String title;
  final bool cat;
  const _TitlePill({required this.title, required this.cat});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: BauDesign.shell,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [BauDesign.shadow],
    ),
    child: CustomPaint(
      painter: const BauStitchPainter(radius: 20, inset: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              cat ? 'assets/paw_cat.png' : 'assets/paw_dog.png',
              width: 26,
              height: 26,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: BauDesign.brown,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Muffin al centro sopra il fumetto: le zampe affondano nel bordo del
/// fumetto, che a sua volta sta sopra il primo pannello.
class _MuffinIntro extends StatelessWidget {
  final Widget panel;
  final String message;
  const _MuffinIntro({required this.panel, required this.message});

  static double _muffinSize(double width) => width >= 900
      ? 170.0
      : width >= 600
      ? 150.0
      : (width * .26).clamp(90.0, 130.0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final muffin = _muffinSize(box.maxWidth);
      final overlap = (muffin * .06).clamp(6.0, 18.0);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              SizedBox(height: muffin - overlap),
              _IntroBubble(message, top: overlap + 20),
              const SizedBox(height: 12),
              panel,
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: muffin,
            child: IgnorePointer(
              child: Center(
                child: Image.asset(
                  'visuals/muffin/nuovo_animale.png',
                  height: muffin,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _IntroBubble extends StatelessWidget {
  final String message;
  final double top;
  const _IntroBubble(this.message, {this.top = 22});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _IntroBubblePainter(),
    child: Padding(
      padding: EdgeInsets.fromLTRB(14, top, 14, 14),
      child: Row(
        children: [
          const Icon(Icons.pets, size: 30, color: Color(0xff3f97d3)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: BauDesign.brown,
                    height: 1.24,
                  ),
                ),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Expanded(child: _Hairline()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.favorite_border,
                        size: 22,
                        color: Color(0xffe23b3b),
                      ),
                    ),
                    Expanded(child: _Hairline()),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.pets, size: 30, color: Color(0xff3f97d3)),
        ],
      ),
    ),
  );
}

class _Hairline extends StatelessWidget {
  const _Hairline();
  @override
  Widget build(BuildContext context) => Container(
    height: 2,
    decoration: BoxDecoration(
      color: const Color(0xff9fd4f2),
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

class _IntroBubblePainter extends CustomPainter {
  const _IntroBubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 30) return;
    final rect = Offset.zero & size;
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(26)),
      );
    canvas.drawShadow(shape, const Color(0x33000000), 4, false);
    canvas.drawPath(shape, Paint()..color = BauDesign.cream);
    canvas.drawPath(
      shape,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final seam = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect.deflate(9), const Radius.circular(19)),
      );
    final thread = Paint()
      ..color = BauDesign.stitch
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in seam.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4.5), thread);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IntroBubblePainter oldDelegate) => false;
}

class _PhotoPicker extends StatelessWidget {
  final String? photo;
  final VoidCallback onTap;
  final VoidCallback? onAdjust;
  final VoidCallback? onClear;
  const _PhotoPicker({
    required this.photo,
    required this.onTap,
    this.onAdjust,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 128,
    child: Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  color: const Color(0xfffffdf6),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xffd0985e),
                    width: 1.6,
                  ),
                  boxShadow: const [BauDesign.shadow],
                ),
                child: CustomPaint(
                  painter: const BauStitchPainter(radius: 17, inset: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: photo == null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.add_a_photo_outlined,
                                size: 30,
                                color: BauDesign.action,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                tr('Aggiungi foto'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: BauDesign.brown,
                                ),
                              ),
                            ],
                          )
                        : Image.file(
                            File(photo!),
                            fit: BoxFit.cover,
                            width: 116,
                            height: 116,
                          ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -2,
              bottom: 2,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Pal.blue,
                    boxShadow: cardShadow,
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ),
            if (onAdjust != null)
              Positioned(
                right: -2,
                top: 2,
                child: GestureDetector(
                  onTap: onAdjust,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: cardShadow,
                    ),
                    child: const Icon(Icons.crop, color: Pal.blue, size: 16),
                  ),
                ),
              ),
            if (onClear != null)
              Positioned(
                left: -2,
                bottom: 2,
                child: GestureDetector(
                  onTap: onClear,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: cardShadow,
                    ),
                    child: const Icon(Icons.close, color: Pal.red, size: 16),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
