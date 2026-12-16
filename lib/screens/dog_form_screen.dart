import '../vet_maps.dart';


import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../app_file_image.dart';
import '../bau_design.dart';
import '../appearance.dart';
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
    appBar: BauAppBar(title: l10n.msgScansionaMicrochip),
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
              l10n.msgInquadraIlCodiceDelMicrochip,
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
  bool _saving = false;
  Dog? _draft;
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
      case 'vetAddress':
        return store.defaultVetAddress;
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
  late final _vetAddress = TextEditingController(
    text: _pre(widget.dog?.vetAddress, (d) => d.vetAddress, 'vetAddress'),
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
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
      );
      if (x == null || !mounted) return;
      final store = context.read<AppStore>();
      final saved = await store.persistFileBytes(await x.readAsBytes(), x.name);
      if (!mounted) return;
      // Editor con riquadro quadrato fisso: si sposta e si ingrandisce la foto.
      await editImage(context, saved, square: true);
      if (mounted) setState(() => _photo = saved);
    } catch (error) {
      if (mounted) showSaveError(context, error);
    }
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
    if (v != null && mounted) setState(() => _chip.text = v);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (_birth == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.warning,
          content: Text(l10n.msgInserisciLaDataDiNascita),
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final store = context.read<AppStore>();
      final dog =
          widget.dog ??
          (_draft ??= Dog(
            id: store.newId(),
            name: '',
            breed: '',
            microchip: '',
            birthDate: _birth!,
          ));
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
        ..vetAddress = _vetAddress.text.trim()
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
      _name,
      _breed,
      _chip,
      _vet,
      _vetPhone,
      _vetMobile,
      _vetAddress,
      _owner,
      _ownerPhone,
      _coat,
      _tattoo,
      _allergies,
      _conditions,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.dog != null;
    final title = editing
        ? l10n.msgModificaA(_type.one)
        : l10n.msgInserimentoA(_type.one);
    return PopScope(
      canPop: !_saving,
      child: Theme(
        data: _screenTheme(Theme.of(context)),
        child: Scaffold(
          backgroundColor: BauPalette.of(context).background,
          body: AbsorbPointer(
            absorbing: _saving,
            child: Stack(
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
                                    message: l10n.msgInserisciIDatiDelTuoAmicoA,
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
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: _saveButton(),
          ),
        ),
      ),
    );
  }

  Widget _saveButton() => BauPrimaryButton(
    label: l10n.msgSalva,
    onTap: _save,
    busy: _saving,
    trailing: Icons.check_rounded,
  );

  Widget _anagraficaPanel() {
    final typePicker = SegmentedButton<AnimalType>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: AnimalType.dog,
          label: Text(l10n.msgCane),
          icon: Image.asset('assets/paw_dog.png', width: 20, height: 20),
        ),
        ButtonSegment(
          value: AnimalType.cat,
          label: Text(l10n.msgGatto),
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
        labelText: l10n.msgNome,
        prefixIcon: Icon(Icons.pets),
      ),
      validator: (v) =>
          v == null || v.trim().isEmpty ? l10n.msgObbligatorio : null,
    );
    return FormSection(
      l10n.msgAnagrafica,
      subtitle: l10n.msgTipoDiAnimaleNomeRazzaMicrochipE,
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
            labelText: l10n.msgRazza,
            prefixIcon: Icon(Icons.category_outlined),
          ),
        ),
        TextFormField(
          controller: _chip,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.msgNumeroMicrochip,
            prefixIcon: const Icon(Icons.memory),
            suffixIcon: IconButton(
              tooltip: l10n.msgScansionaBarcode,
              icon: const Icon(Icons.qr_code_scanner, color: Pal.cyan),
              onPressed: _scan,
            ),
          ),
        ),
        DateField(
          label: l10n.msgDataApplicazioneMicrochipOpzionale,
          value: _chipDate,
          lastDate: DateTime.now(),
          onChanged: (d) => setState(() => _chipDate = d),
          onClear: () => setState(() => _chipDate = null),
        ),
        DateField(
          label: _type == AnimalType.cat
              ? l10n.msgIscrizioneAnagrafeFelinaOpzionale
              : l10n.msgIscrizioneAnagrafeCaninaOpzionale,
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
    l10n.msgDatiSanitari,
    subtitle: l10n.msgSessoMantelloAllergieEPatologie,
    children: [
      SegmentedButton<String>(
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: 'Maschio',
            label: Text(l10n.msgMaschio),
            icon: const Icon(Icons.male),
          ),
          ButtonSegment(
            value: 'Femmina',
            label: Text(l10n.msgFemmina),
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
            _sex == 'Femmina' ? l10n.petSpayed : l10n.petNeutered,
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
          labelText: l10n.msgColoreDelMantelloESegniParticolari,
          prefixIcon: const Icon(Icons.palette_outlined),
          suffixIcon: MicButton(controller: _coat),
        ),
      ),
      TextFormField(
        controller: _tattoo,
        decoration: InputDecoration(
          labelText: l10n.msgTatuaggioOpzionale,
          prefixIcon: const Icon(Icons.edit_outlined),
        ),
      ),
      DropdownButtonFormField<String>(
        key: ValueKey('blood_${_type.name}'),
        initialValue: _blood.isEmpty ? null : _blood,
        decoration: InputDecoration(
          labelText: l10n.msgGruppoSanguigno,
          prefixIcon: const Icon(Icons.bloodtype_outlined),
        ),
        items: [
          for (final b in bloodTypesFor(_type))
            DropdownMenuItem(value: b, child: Text(tr(b))),
        ],
        onChanged: (v) => setState(() => _blood = v ?? ''),
      ),
      TextFormField(
        controller: _allergies,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l10n.msgAllergie,
          prefixIcon: const Icon(Icons.warning_amber_outlined),
          suffixIcon: MicButton(controller: _allergies),
        ),
      ),
      TextFormField(
        controller: _conditions,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l10n.msgPatologieCroniche,
          prefixIcon: const Icon(Icons.monitor_heart_outlined),
          suffixIcon: MicButton(controller: _conditions),
        ),
      ),
    ],
  );

  Widget _contactsPanel() => FormSection(
    l10n.msgContatti,
    subtitle: l10n.msgProprietarioEVeterinarioDiFiducia,
    children: [
      TextFormField(
        controller: _owner,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: l10n.msgProprietario,
          prefixIcon: Icon(Icons.person_outline),
        ),
      ),
      TextFormField(
        controller: _ownerPhone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: l10n.msgTelefonoProprietario,
          prefixIcon: const Icon(Icons.phone_android_outlined),
        ),
      ),
      TextFormField(
        controller: _vet,
        decoration: InputDecoration(
          labelText: l10n.msgVeterinarioOpzionale,
          prefixIcon: const Icon(Icons.local_hospital_outlined),
        ),
      ),
      TextFormField(
        controller: _vetAddress,
        keyboardType: TextInputType.streetAddress,
        decoration: InputDecoration(
          labelText: l10n.msgIndirizzoVeterinario,
          prefixIcon: const Icon(Icons.location_on_outlined),
          suffixIcon: IconButton(
            tooltip: l10n.msgNavigazione,
            onPressed: () => openVetNavigation(context, _vetAddress.text),
            icon: const Icon(Icons.directions),
          ),
        ),
      ),
      TextFormField(
        controller: _vetPhone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: l10n.msgTelefonoVeterinarioFisso,
          prefixIcon: const Icon(Icons.phone_outlined),
        ),
      ),
      TextFormField(
        controller: _vetMobile,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: l10n.msgTelefonoVeterinarioMobileWhatsApp,
          prefixIcon: const Icon(Icons.phone_android_outlined),
        ),
      ),
    ],
  );
}

/// Tema locale della pagina: campi bianchi con bordo sabbia e controlli
/// arrotondati, come nel template approvato. Non tocca il tema globale.
ThemeData _screenTheme(ThemeData base) {
  final palette = base.extension<BauPalette>() ?? BauPalette.baseline;
  OutlineInputBorder line(Color color, [double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  const brown = BauDesign.brown;
  return base.copyWith(
    scaffoldBackgroundColor: palette.background,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface(const Color(0xfffffdf6)),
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
      border: line(palette.outline(const Color(0xffd0985e))),
      enabledBorder: line(palette.outline(const Color(0xffd0985e))),
      disabledBorder: line(const Color(0xffe5d3b4)),
      focusedBorder: line(palette.accent, 1.8),
      errorBorder: line(Pal.red, 1.2),
      focusedErrorBorder: line(Pal.red, 1.6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.surfaceTint(const Color(0xfff6e2ba))
              : palette.surface(const Color(0xfffffdf6)),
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
    height: 58,
    child: Row(
      children: [
        const BauBackButton(),
        const SizedBox(width: 8),
        Expanded(child: BauTitle(title)),
        const SizedBox(width: 52),
      ],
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
                  'assets/muffin_nuovo_animale.webp',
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
      padding: EdgeInsets.fromLTRB(20, top, 20, 22),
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
    final seamBounds = BauStitchPainter.boundsFor(
      rect.deflate(1),
      radius: 26,
      inset: 10,
    );
    if (seamBounds == null) return;
    final seam = Path()..addRRect(seamBounds);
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
                  color: BauPalette.of(context)
                      .surface(const Color(0xfffffdf6)),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xffd0985e),
                    width: 1.6,
                  ),
                  boxShadow: const [BauDesign.shadow],
                ),
                child: CustomPaint(
                  painter: const BauStitchPainter(radius: 20.4, inset: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20.4),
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
                                l10n.msgAggiungiFoto,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: BauDesign.brown,
                                ),
                              ),
                            ],
                          )
                        : AppFileImage(
                            path: photo!,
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
