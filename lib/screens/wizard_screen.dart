import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../store.dart';
import '../theme.dart';
import '../gemini_service.dart' show AiProvider;
import 'backup_screen.dart';
import 'dog_list_screen.dart' show BauHeaderBlock;
import 'dog_form_screen.dart';
import '../l10n.dart';

class WizardScreen extends StatefulWidget {
  const WizardScreen({super.key});
  @override
  State<WizardScreen> createState() => _WizardScreenState();
}

class _WizardScreenState extends State<WizardScreen> {
  // 0 benvenuto, 1 animale, 2 proprietario, 3 veterinario, 4 assistente AI, 5 fine
  int _step = 0;
  static const _steps = 6;
  final _ownerName = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _vetName = TextEditingController();
  final _vetPhone = TextEditingController();
  final _vetMobile = TextEditingController();
  final _aiKey = TextEditingController();
  bool _aiOn = false;
  bool _aiHide = true;
  AiProvider _aiProv = AiProvider.gemini;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppStore>();
    _aiProv = st.provider == AiProvider.custom
        ? AiProvider.gemini
        : st.provider;
    _aiKey.text = st.keyFor(_aiProv);
    _aiOn = _aiKey.text.isNotEmpty;
    context.read<AppStore>().wizardInProgress = true;
  }

  @override
  void dispose() {
    _ownerName.dispose();
    _ownerPhone.dispose();
    _vetName.dispose();
    _vetPhone.dispose();
    _vetMobile.dispose();
    _aiKey.dispose();
    super.dispose();
  }

  Future<void> _saveAi() async {
    if (!_aiOn) return;
    final store = context.read<AppStore>();
    final key = _aiKey.text.trim();
    if (key.isEmpty) return;
    await store.setProvider(_aiProv);
    await store.setApiKey(_aiProv, key);
  }

  Future<void> _finish() async {
    final store = context.read<AppStore>();
    await _saveAi();
    await store.completeWizard();
  }

  Future<void> _saveAiAndNext() async {
    await _saveAi();
    if (mounted) setState(() => _step = 5);
  }

  Future<void> _scanVet() async {
    final v = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScanPage()),
    );
    if (v == null || !mounted) return;
    String? name;
    String? phone;
    for (final line in v.split('\n')) {
      final t = line.trim();
      if (t.startsWith('Veterinario:')) {
        name = t.substring('Veterinario:'.length).trim();
      }
      if (t.startsWith('Tel vet (mobile):')) {
        _vetMobile.text = t.substring('Tel vet (mobile):'.length).trim();
      } else if (t.startsWith('Tel vet (fisso):')) {
        _vetPhone.text = t.substring('Tel vet (fisso):'.length).trim();
      } else if (t.startsWith('Tel vet:')) {
        phone = t.substring('Tel vet:'.length).trim();
      }
    }
    if (name != null) _vetName.text = name;
    if (phone != null && _vetPhone.text.isEmpty) _vetPhone.text = phone;
    if (name == null && phone == null) {
      final digits = v.replaceAll(RegExp(r'[^0-9+]'), '');
      if (digits.length >= 6) _vetMobile.text = v.trim();
    }
    setState(() {});
  }

  Future<void> _saveOwnerAndNext() async {
    await context.read<AppStore>().setDefaults(
      ownerName: _ownerName.text.trim(),
      ownerPhone: _ownerPhone.text.trim(),
    );
    setState(() => _step = 3);
  }

  Future<void> _saveVetAndNext() async {
    await context.read<AppStore>().setDefaults(
      vetName: _vetName.text.trim(),
      vetPhone: _vetPhone.text.trim(),
      vetMobile: _vetMobile.text.trim(),
    );
    setState(() => _step = 4);
  }

  Future<void> _restore() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BackupScreen()),
    );
    if (!mounted) return;
    await context.read<AppStore>().completeWizard();
  }

  static const _labels = [
    'Benvenuto',
    'Animale',
    'Proprietario',
    'Veterinario',
    'Assistente AI',
    'Fine',
  ];

  /// Un solo punto in cui collegare l'immagine di Muffin di ogni passo.
  /// Passi senza immagine (null) non mostrano nulla.
  static const _stepMuffin = <int, String>{
    0: 'assets/muffin_wizard_1.png',
    1: 'assets/muffin_wizard_2.png',
    2: 'assets/muffin_wizard_3.png',
    3: 'assets/muffin_wizard_4.png',
    4: 'assets/muffin_wizard_5.png',
    5: 'assets/muffin_wizard_6.png',
  };

  static const _brown = BauDesign.brown;

  void _go(int step) => setState(() => _step = step);

  Widget _stepper() {
    return BauPanel(
      color: const Color(0xfff7ead4),
      radius: 26,
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / _steps;
          return Stack(
            children: [
              Positioned(
                top: 17,
                left: cell / 2,
                right: cell / 2,
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: const Color(0xffd9bf95),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 300),
                    widthFactor: _step / (_steps - 1),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xff3aa864),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < _steps; i++) Expanded(child: _stepDot(i)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stepDot(int i) {
    final done = i < _step;
    final active = i == _step;
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: active ? Pal.gradient : null,
            color: done
                ? const Color(0xff3aa864)
                : (active ? null : const Color(0xfffbf3e0)),
            border: Border.all(
              color: (active || done) ? Colors.white : const Color(0xffd0985e),
              width: 2,
            ),
            boxShadow: active ? const [BauDesign.shadow] : null,
          ),
          child: done
              ? const Icon(Icons.check, size: 18, color: Colors.white)
              : Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: active ? Colors.white : const Color(0xff9a7a52),
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Text(
            tr(_labels[i]),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.05,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? BauDesign.action : _brown,
            ),
          ),
        ),
      ],
    );
  }

  Widget _card(Widget child) => BauPanel(
    color: BauDesign.shell,
    radius: 30,
    padding: const EdgeInsets.all(18),
    child: SizedBox(width: double.infinity, child: child),
  );

  Widget _pill(String label, VoidCallback onTap, {IconData? icon}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xfffbf1dd),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BauDesign.shadow],
          ),
          child: CustomPaint(
            painter: const BauStitchPainter(radius: 22, inset: 4),
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: BauDesign.action),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: BauDesign.action,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback onPressed) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            gradient: Pal.gradient,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BauDesign.shadow],
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buttons() {
    if (_step == 0) {
      return Row(
        children: [
          Flexible(child: _pill(tr('Salta wizard'), _finish)),
          const SizedBox(width: 12),
          Flexible(child: _primaryButton(tr('Inizia'), () => _go(1))),
        ],
      );
    }
    if (_step == _steps - 1) {
      return Row(
        children: [
          Flexible(
            child: _pill(
              tr('Indietro'),
              () => _go(_step - 1),
              icon: Icons.arrow_back,
            ),
          ),
        ],
      );
    }
    final VoidCallback next = switch (_step) {
      2 => _saveOwnerAndNext,
      3 => _saveVetAndNext,
      4 => _saveAiAndNext,
      5 => _finish,
      _ => () => _go(_step + 1),
    };
    return Row(
      children: [
        Flexible(
          child: _pill(
            tr('Indietro'),
            () => _go(_step - 1),
            icon: Icons.arrow_back,
          ),
        ),
        const SizedBox(width: 8),
        if (_step < _steps - 1) ...[
          Flexible(child: _pill(tr('Salta'), _finish)),
          const SizedBox(width: 8),
        ],
        Flexible(
          flex: 3,
          child: _primaryButton(
            tr(_step == _steps - 1 ? 'Fine' : 'Avanti'),
            next,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Baloo2',
            color: BauDesign.brown,
            height: 1.2,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
                      children: [
                        BauHeaderBlock(panel: _stepper()),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.08, 0),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: KeyedSubtree(
                            key: ValueKey(_step),
                            child: _buildStep(),
                          ),
                        ),
                        if (_step == 0)
                          Center(
                            child: TextButton.icon(
                              onPressed: _restore,
                              icon: const Icon(Icons.cloud_download_outlined),
                              label: Text(tr('Ripristina un backup esistente')),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      4,
                      14,
                      12 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: _buttons(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _welcome() {
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final art = Image.asset(
            'assets/muffin_wizard_1.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          final text = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Ciao!'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              Text(
                tr('Sono Muffin!'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Ti aiuterò a configurare BauBook passo dopo passo, per gestire al meglio i tuoi amici a 4 zampe!',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              const Icon(Icons.favorite_border, color: Color(0xffd83a3a)),
            ],
          );
          final features = IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _feature(
                  Image.asset('assets/paw_dog.png', height: 40),
                  'Aggiungi i tuoi animali',
                ),
                _featureDivider(),
                _feature(
                  const Icon(
                    Icons.badge_outlined,
                    size: 40,
                    color: BauDesign.action,
                  ),
                  'Configura i tuoi dati',
                ),
                _featureDivider(),
                _feature(
                  const Icon(
                    Icons.medical_services_outlined,
                    size: 40,
                    color: BauDesign.action,
                  ),
                  'Imposta il veterinario',
                ),
              ],
            ),
          );
          return Column(
            children: [
              if (narrow) ...[
                SizedBox(height: 190, child: art),
                text,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 11, child: art),
                    const SizedBox(width: 6),
                    Expanded(flex: 10, child: text),
                  ],
                ),
              const SizedBox(height: 16),
              features,
            ],
          );
        },
      ),
    );
  }

  Widget _feature(Widget icon, String label) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          SizedBox(height: 42, child: icon),
          const SizedBox(height: 6),
          Text(
            tr(label),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _featureDivider() =>
      Container(width: 1.5, color: const Color(0xffd9bf95));

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _welcome();
      case 1:
        return _animalStep();
      case 2:
        return _ownerStep();
      case 3:
        return _vetStep();
      case 4:
        return _aiStep();
      default:
        return _doneStep();
    }
  }

  Widget _primaryButtonCompact(
    String label,
    IconData icon,
    VoidCallback onTap,
  ) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          gradient: Pal.gradient,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BauDesign.shadow],
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: Colors.white),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _infoRow(Widget icon, String text, {bool highlight = false}) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 24, height: 24, child: Center(child: icon)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: highlight
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : EdgeInsets.zero,
      decoration: highlight
          ? BoxDecoration(
              color: const Color(0xffd9ecfb),
              borderRadius: BorderRadius.circular(16),
            )
          : null,
      child: row,
    );
  }

  Widget _cream(Widget field) => Container(
    decoration: BoxDecoration(
      color: const Color(0xfffff9ec),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xffe3c9a0), width: 1.5),
    ),
    child: field,
  );

  InputDecoration _creamDeco(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: BauDesign.action),
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
  );

  Widget _ownerStep() {
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final art = Image.asset(
            'assets/muffin_wizard_3.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          const blue = BauDesign.action;
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('I tuoi dati'),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              _infoRow(
                Image.asset('assets/paw_dog.png', height: 20),
                tr(
                  'I tuoi dati aiutano a personalizzare i libretti e a identificarti come proprietario.',
                ),
              ),
              _infoRow(
                const Icon(Icons.lock_outline, size: 20, color: blue),
                tr(
                  'Restano riservati, salvati sul dispositivo e non vengono inviati ai servizi AI.',
                ),
                highlight: true,
              ),
              _infoRow(
                const Icon(Icons.info_outline, size: 20, color: blue),
                tr('Sono facoltativi e modificabili in qualsiasi momento.'),
              ),
              _infoRow(
                const Icon(Icons.qr_code_2, size: 20, color: blue),
                tr(
                  'Il telefono compare nel QR di emergenza e nel PDF solo se lo inserisci.',
                ),
              ),
            ],
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (narrow) ...[
                SizedBox(height: 170, child: art),
                const SizedBox(height: 8),
                info,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 4, child: art),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: info),
                  ],
                ),
              const SizedBox(height: 12),
              _cream(
                TextField(
                  controller: _ownerName,
                  textCapitalization: TextCapitalization.words,
                  decoration: _creamDeco(
                    tr('Proprietario'),
                    Icons.person_outline,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _cream(
                TextField(
                  controller: _ownerPhone,
                  keyboardType: TextInputType.phone,
                  decoration: _creamDeco(
                    tr('Telefono proprietario'),
                    Icons.phone_android_outlined,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _vetStep() {
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final wide = box.maxWidth >= 440;
          final art = Image.asset(
            'assets/muffin_wizard_4.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          final info = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Il tuo veterinario'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Inserisci i dati del tuo veterinario di fiducia. È facoltativo e potrai aggiungerli o modificarli in qualsiasi momento.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              const Icon(Icons.favorite_border, color: Color(0xffd83a3a)),
            ],
          );
          final phone = _cream(
            TextField(
              controller: _vetPhone,
              keyboardType: TextInputType.phone,
              decoration: _creamDeco(
                tr('Telefono veterinario (fisso)'),
                Icons.phone_outlined,
              ),
            ),
          );
          final mobile = _cream(
            TextField(
              controller: _vetMobile,
              keyboardType: TextInputType.phone,
              decoration: _creamDeco(
                tr('Telefono veterinario (mobile/WhatsApp)'),
                Icons.phone_android_outlined,
              ),
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (narrow) ...[
                SizedBox(height: 170, child: art),
                const SizedBox(height: 8),
                info,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 4, child: art),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: info),
                  ],
                ),
              const SizedBox(height: 14),
              _cream(
                TextField(
                  controller: _vetName,
                  textCapitalization: TextCapitalization.words,
                  decoration: _creamDeco(
                    tr('Veterinario (opzionale)'),
                    Icons.local_hospital_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (wide)
                Row(
                  children: [
                    Expanded(child: phone),
                    const SizedBox(width: 10),
                    Expanded(child: mobile),
                  ],
                )
              else ...[
                phone,
                const SizedBox(height: 12),
                mobile,
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _scanVet,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(tr('Scansiona QR code')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _aiStep() {
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final art = Image.asset(
            'assets/muffin_wizard_5.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          final info = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Assistente AI'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Vuoi attivare l’Assistente di BauBook? Ti aiuterà con consigli e informazioni utili sui tuoi animali.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              const Icon(Icons.favorite_border, color: Color(0xffd83a3a)),
            ],
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (narrow) ...[
                SizedBox(height: 170, child: art),
                const SizedBox(height: 8),
                info,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 4, child: art),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: info),
                  ],
                ),
              const SizedBox(height: 14),
              _cream(
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    value: _aiOn,
                    onChanged: (v) => setState(() => _aiOn = v),
                    secondary: const Icon(
                      Icons.smart_toy_outlined,
                      color: BauDesign.action,
                    ),
                    title: Text(
                      tr('Attiva l’Assistente AI'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              if (_aiOn) ...[
                const SizedBox(height: 12),
                _cream(
                  DropdownButtonFormField<AiProvider>(
                    initialValue: _aiProv,
                    isExpanded: true,
                    decoration: _creamDeco(
                      tr('Quale IA vuoi usare?'),
                      Icons.hub_outlined,
                    ),
                    items: [
                      for (final p in AiProvider.values)
                        if (p != AiProvider.custom)
                          DropdownMenuItem(
                            value: p,
                            child: Text(
                              p.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                    ],
                    onChanged: (p) async {
                      if (p == null) return;
                      await _saveAi();
                      if (!mounted) return;
                      setState(() {
                        _aiProv = p;
                        _aiKey.text = context.read<AppStore>().keyFor(p);
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _cream(
                  TextField(
                    controller: _aiKey,
                    obscureText: _aiHide,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: _creamDeco('API key', Icons.key_outlined)
                        .copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _aiHide
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(() => _aiHide = !_aiHide),
                          ),
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: const Color(0xffd9ecfb),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => launchUrl(
                      Uri.parse('https://${_aiProv.keyUrl}'),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.help_outline,
                            size: 22,
                            color: BauDesign.action,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              trp(
                                'Come ottenere una API key gratuita? Registrati su {u}',
                                {'u': _aiProv.keyUrl},
                              ),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: BauDesign.action,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.open_in_new,
                            size: 18,
                            color: BauDesign.action,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _summaryItem(IconData icon, String label, bool ok) {
    return Row(
      children: [
        Icon(icon, size: 20, color: BauDesign.action),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),
        Icon(
          ok ? Icons.check_circle : Icons.remove_circle_outline,
          size: 20,
          color: ok ? const Color(0xff3aa864) : const Color(0xffb5a58c),
        ),
      ],
    );
  }

  Widget _doneStep() {
    final store = context.watch<AppStore>();
    final items = [
      (Icons.pets, tr('Primo animale'), store.dogs.isNotEmpty),
      (
        Icons.person_outline,
        tr('Proprietario (opzionale)'),
        _ownerName.text.trim().isNotEmpty || _ownerPhone.text.trim().isNotEmpty,
      ),
      (
        Icons.local_hospital_outlined,
        tr('Veterinario (opzionale)'),
        _vetName.text.trim().isNotEmpty ||
            _vetPhone.text.trim().isNotEmpty ||
            _vetMobile.text.trim().isNotEmpty,
      ),
      (
        Icons.smart_toy_outlined,
        tr('Assistente AI (opzionale)'),
        store.apiKeys.values.any((k) => k.trim().isNotEmpty),
      ),
    ];
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final cols = box.maxWidth < 380 ? 1 : 2;
          final art = Image.asset(
            _stepMuffin[5]!,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          final info = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Tutto pronto!'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Hai completato la configurazione iniziale di BauBook!'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              const Icon(Icons.favorite_border, color: Color(0xffd83a3a)),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Ora puoi iniziare a gestire la salute, le scadenze e tutto ciò che riguarda i tuoi amici a 4 zampe.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.25),
              ),
            ],
          );
          final summary = Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: const Color(0xffd9ecfb),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Cosa hai impostato:'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < items.length; i += cols) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Row(
                    children: [
                      for (
                        var j = i;
                        j < i + cols && j < items.length;
                        j++
                      ) ...[
                        if (j > i) const SizedBox(width: 12),
                        Expanded(
                          child: _summaryItem(
                            items[j].$1,
                            items[j].$2,
                            items[j].$3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (narrow) ...[
                SizedBox(height: 170, child: art),
                const SizedBox(height: 8),
                info,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 4, child: art),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: info),
                  ],
                ),
              const SizedBox(height: 14),
              summary,
              const SizedBox(height: 14),
              _primaryButton(tr('Inizia a usare BauBook'), _finish),
              const SizedBox(height: 10),
              _pill(
                tr('Aggiungi un altro animale'),
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DogFormScreen()),
                ),
                icon: Icons.add,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _animalStep() {
    final dogs = context.watch<AppStore>().dogs;
    return _card(
      LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 300;
          final art = Image.asset(
            'assets/muffin_wizard_2.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
          final text = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Il tuo primo amico a 4 zampe'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Inserisci i dati del tuo animale. Potrai aggiungerne altri in qualsiasi momento!',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              const Icon(Icons.favorite_border, color: Color(0xffd83a3a)),
            ],
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (narrow) ...[
                SizedBox(height: 170, child: art),
                const SizedBox(height: 8),
                text,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: art),
                    const SizedBox(width: 8),
                    Expanded(flex: 6, child: text),
                  ],
                ),
              const SizedBox(height: 16),
              _primaryButtonCompact(tr('Aggiungi animale'), Icons.add, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DogFormScreen()),
                );
              }),
              if (dogs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Color(0xff3aa864),
                      size: 20,
                    ),
                    Text(
                      trp('{n} animali aggiunti: {names}', {
                        'n': '${dogs.length}',
                        'names': dogs.map((d) => d.name).join(', '),
                      }),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
