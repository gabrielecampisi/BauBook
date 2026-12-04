import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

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
        appBar: AppBar(
          title: Text(tr('Scansiona microchip')),
          bottom: const PreferredSize(preferredSize: Size.fromHeight(3), child: AccentLine()),
        ),
        body: Stack(children: [
          MobileScanner(
            onDetect: (capture) {
              final v = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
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
              child: Text(tr('Inquadra il codice del microchip'),
                  style: TextStyle(color: Colors.white, fontSize: 13)),
            ),
          ),
        ]),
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
      case 'ownerName': return store.defaultOwnerName;
      case 'ownerPhone': return store.defaultOwnerPhone;
      case 'vetName': return store.defaultVetName;
      case 'vetPhone': return store.defaultVetPhone;
      case 'vetMobile': return store.defaultVetMobile;
    }
    return '';
  }

  late final _vet = TextEditingController(text: _pre(widget.dog?.vetName, (d) => d.vetName, 'vetName'));
  late final _vetPhone = TextEditingController(text: _pre(widget.dog?.vetPhone, (d) => d.vetPhone, 'vetPhone'));
  late final _vetMobile = TextEditingController(text: _pre(widget.dog?.vetMobile, (d) => d.vetMobile, 'vetMobile'));
  late final _owner = TextEditingController(text: _pre(widget.dog?.ownerName, (d) => d.ownerName, 'ownerName'));
  late final _ownerPhone = TextEditingController(text: _pre(widget.dog?.ownerPhone, (d) => d.ownerPhone, 'ownerPhone'));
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
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400);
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
        context, MaterialPageRoute(builder: (_) => const BarcodeScanPage()));
    if (v != null) setState(() => _chip.text = v);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_birth == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Inserisci la data di nascita'))));
      return;
    }
    final store = context.read<AppStore>();
    final dog = widget.dog ??
        Dog(id: store.newId(), name: '', breed: '', microchip: '', birthDate: _birth!);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(editing
            ? trp('Modifica {a}', {'a': _type.one})
            : trp('Nuovo {a}', {'a': _type.one})),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(3), child: AccentLine()),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
          ),
          child: FilledButton.icon(
            onPressed: _save,
            icon: Icon(editing ? Icons.check : Icons.add, size: 20),
            label: Text(editing ? 'Salva modifiche' : trp('Aggiungi {a}', {'a': _type.one})),
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            _PhotoPicker(
              photo: _photo,
              name: _name.text.trim(),
              onTap: _pickPhoto,
              onAdjust: _photo == null ? null : _adjustPhoto,
              onClear: _photo == null ? null : () => setState(() => _photo = null),
            ),
            const SizedBox(height: 20),
            FormSection('Anagrafica',
                subtitle: 'Tipo di animale, nome, razza, microchip e date ufficiali',
                children: [
                  SegmentedButton<AnimalType>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: AnimalType.dog,
                          label: Text(tr('Cane')),
                          icon: Image.asset('assets/paw_dog.png', width: 20, height: 20)),
                      ButtonSegment(
                          value: AnimalType.cat,
                          label: Text(tr('Gatto')),
                          icon: Image.asset('assets/paw_cat.png', width: 20, height: 20)),
                    ],
                    selected: {_type},
                    onSelectionChanged: (s) => setState(() {
                      _type = s.first;
                      // Un gruppo sanguigno da cane non vale per un gatto.
                      if (!bloodTypesFor(_type).contains(_blood)) _blood = '';
                    }),
                  ),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: tr('Nome'), prefixIcon: Icon(Icons.pets)),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Obbligatorio' : null,
                  ),
                  TextFormField(
                    controller: _breed,
                    textCapitalization: TextCapitalization.words,
                    decoration:
                        InputDecoration(labelText: tr('Razza'), prefixIcon: Icon(Icons.category_outlined)),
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
                ]),
            FormSection('Dati sanitari',
                subtitle: 'Sesso, mantello, allergie e patologie',
                children: [
                  SegmentedButton<String>(
                    emptySelectionAllowed: true,
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: 'Maschio', label: Text(tr('Maschio')), icon: const Icon(Icons.male)),
                      ButtonSegment(
                          value: 'Femmina', label: Text(tr('Femmina')), icon: const Icon(Icons.female)),
                    ],
                    selected: {if (_sex.isNotEmpty) _sex},
                    onSelectionChanged: (s) => setState(() => _sex = s.isEmpty ? '' : s.first),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_sex == 'Femmina' ? 'Sterilizzata' : 'Sterilizzato / castrato',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    value: _neutered,
                    onChanged: (v) => setState(() => _neutered = v),
                  ),
                  TextFormField(
                    controller: _coat,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                        labelText: tr('Colore del mantello e segni particolari'),
                        prefixIcon: const Icon(Icons.palette_outlined),
                        suffixIcon: MicButton(controller: _coat)),
                  ),
                  TextFormField(
                    controller: _tattoo,
                    decoration: InputDecoration(
                        labelText: tr('Tatuaggio (opzionale)'),
                        prefixIcon: const Icon(Icons.edit_outlined)),
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey('blood_${_type.name}'),
                    initialValue: _blood.isEmpty ? null : _blood,
                    decoration: InputDecoration(
                        labelText: tr('Gruppo sanguigno'),
                        prefixIcon: const Icon(Icons.bloodtype_outlined)),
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
                        suffixIcon: MicButton(controller: _allergies)),
                  ),
                  TextFormField(
                    controller: _conditions,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                        labelText: tr('Patologie croniche'),
                        prefixIcon: const Icon(Icons.monitor_heart_outlined),
                        suffixIcon: MicButton(controller: _conditions)),
                  ),
                ]),
            FormSection('Contatti', subtitle: 'Proprietario e veterinario di fiducia', children: [
              TextFormField(
                controller: _owner,
                textCapitalization: TextCapitalization.words,
                decoration:
                    InputDecoration(labelText: tr('Proprietario'), prefixIcon: Icon(Icons.person_outline)),
              ),
              TextFormField(
                controller: _ownerPhone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                    labelText: tr('Telefono proprietario'),
                    prefixIcon: const Icon(Icons.phone_android_outlined)),
              ),
              TextFormField(
                controller: _vet,
                decoration: InputDecoration(
                    labelText: tr('Veterinario (opzionale)'),
                    prefixIcon: const Icon(Icons.local_hospital_outlined)),
              ),
              TextFormField(
                controller: _vetPhone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                    labelText: tr('Telefono veterinario (fisso)'),
                    prefixIcon: const Icon(Icons.phone_outlined)),
              ),
              TextFormField(
                controller: _vetMobile,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                    labelText: tr('Telefono veterinario (mobile/WhatsApp)'),
                    prefixIcon: const Icon(Icons.phone_android_outlined)),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  final String? photo;
  final String name;
  final VoidCallback onTap;
  final VoidCallback? onAdjust;
  final VoidCallback? onClear;
  const _PhotoPicker(
      {required this.photo, required this.name, required this.onTap, this.onAdjust, this.onClear});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            GestureDetector(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(38),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(35),
                  child: Container(
                    width: 104,
                    height: 104,
                    color: Pal.tint,
                    child: photo == null
                        ? const Icon(Icons.add_a_photo_outlined, size: 30, color: Pal.blue)
                        : Image.file(File(photo!), fit: BoxFit.cover, width: 104, height: 104),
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
                  child: const Icon(Icons.edit_outlined, color: Colors.white, size: 16),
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
          ]),
          const SizedBox(height: 10),
          Text(name.isEmpty ? tr('Aggiungi la foto') : name,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Pal.muted)),
          if (photo == null)
            Text(tr('Tocca per scegliere dalla galleria'),
                style: TextStyle(fontSize: 11.5, color: Pal.muted)),
        ]),
      );
}
