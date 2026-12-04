import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import 'backup_screen.dart';
import 'dog_form_screen.dart';
import '../l10n.dart';

class WizardScreen extends StatefulWidget {
  const WizardScreen({super.key});
  @override
  State<WizardScreen> createState() => _WizardScreenState();
}

class _WizardScreenState extends State<WizardScreen> {
  int _step = 0; // 0 owner, 1 vet, 2 first animal
  final _ownerName = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _vetName = TextEditingController();
  final _vetPhone = TextEditingController();
  final _vetMobile = TextEditingController();

  @override
  void dispose() {
    _ownerName.dispose();
    _ownerPhone.dispose();
    _vetName.dispose();
    _vetPhone.dispose();
    _vetMobile.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await context.read<AppStore>().completeWizard();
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
    setState(() => _step = 1);
  }

  Future<void> _saveVetAndNext() async {
    await context.read<AppStore>().setDefaults(
      vetName: _vetName.text.trim(),
      vetPhone: _vetPhone.text.trim(),
      vetMobile: _vetMobile.text.trim(),
    );
    setState(() => _step = 2);
  }

  Future<void> _restore() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BackupScreen()),
    );
    if (!mounted) return;
    await context.read<AppStore>().completeWizard();
  }

  Widget _skipButton() {
    return TextButton(
      onPressed: () {
        if (_step < 2) {
          setState(() => _step++);
        } else {
          _finish();
        }
      },
      child: Text(tr('Salta')),
    );
  }

  static const _stepIcons = [
    Icons.person_outline,
    Icons.local_hospital_outlined,
    Icons.pets,
  ];

  Widget _header(bool dark) {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset('assets/app_icon.png', width: 56, height: 56),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Benvenuto in BauBook'),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: dark ? Colors.white : Pal.navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                trp('Passaggio {n} / {t}', {'n': '${_step + 1}', 't': '3'}),
                style: TextStyle(
                  fontSize: 13,
                  color: dark ? Colors.white70 : Pal.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepper(bool dark) {
    final children = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final done = i < _step;
      final active = i == _step;
      children.add(
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: active ? 40 : 34,
          height: active ? 40 : 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: (done || active) ? Pal.gradient : null,
            color: (done || active)
                ? null
                : (dark ? const Color(0xFF26374D) : Pal.tintStrong),
            boxShadow: active ? cardShadow : null,
          ),
          child: Icon(
            done ? Icons.check : _stepIcons[i],
            size: active ? 22 : 18,
            color: (done || active)
                ? Colors.white
                : (dark ? Colors.white54 : Pal.muted),
          ),
        ),
      );
      if (i < 2) {
        children.add(
          Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: dark ? const Color(0xFF26374D) : Pal.tintStrong,
              ),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 300),
                widthFactor: i < _step ? 1 : 0,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: Pal.blueLight,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return Row(children: children);
  }

  Widget _card(Widget child, bool dark) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF172433)
            : Colors.white.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: dark ? const Color(0xFF26374D) : Pal.line),
        boxShadow: cardShadow,
      ),
      child: child,
    );
  }

  Widget _primaryButton(String label, IconData icon, VoidCallback onPressed) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: Pal.gradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: cardShadow,
      ),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: dark
                      ? const [Color(0xFF0E1A2A), Color(0xFF16213A)]
                      : const [Color(0xFFEAF0FF), Color(0xFFF3ECFF)],
                ),
              ),
            ),
          ),
          Positioned(
            right: -30,
            top: 60,
            child: Icon(
              Icons.pets,
              size: 160,
              color: Pal.blue.withValues(alpha: .06),
            ),
          ),
          Positioned(
            left: -40,
            bottom: 80,
            child: Icon(
              Icons.pets,
              size: 200,
              color: Pal.pink.withValues(alpha: .05),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(dark),
                  const SizedBox(height: 20),
                  _stepper(dark),
                  const SizedBox(height: 20),
                  Expanded(
                    child: AnimatedSwitcher(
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
                        child: _buildStep(dark),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (_step > 0)
                        TextButton.icon(
                          onPressed: () => setState(() => _step--),
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: Text(tr('Indietro')),
                        ),
                      _skipButton(),
                      const Spacer(),
                      if (_step == 0)
                        _primaryButton(
                          tr('Avanti'),
                          Icons.arrow_forward,
                          _saveOwnerAndNext,
                        )
                      else if (_step == 1)
                        _primaryButton(
                          tr('Avanti'),
                          Icons.arrow_forward,
                          _saveVetAndNext,
                        )
                      else
                        _primaryButton(
                          tr('Aggiungi animale'),
                          Icons.add,
                          () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const DogFormScreen(),
                              ),
                            );
                            if (mounted) _finish();
                          },
                        ),
                    ],
                  ),
                  if (_step == 0) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _restore,
                      icon: const Icon(Icons.cloud_download_outlined),
                      label: Text(tr('Ripristina un backup esistente')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(bool dark) {
    switch (_step) {
      case 0:
        return ListView(
          children: [
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Dati proprietario'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Nessun dato obbligatorio.'),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Pal.tint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Pal.line),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 18,
                          color: Pal.blue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              'Tutti i dati restano salvati solo sul tuo dispositivo: nessuna informazione viene condivisa o inviata a server esterni.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: Colors.grey.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _ownerName,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr('Proprietario'),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ownerPhone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: tr('Telefono proprietario'),
                      prefixIcon: const Icon(Icons.phone_android_outlined),
                    ),
                  ),
                ],
              ),
              dark,
            ),
          ],
        );
      case 1:
        return ListView(
          children: [
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Dati veterinario'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      'Nessun dato obbligatorio. Il numero mobile è quello usato per WhatsApp.',
                    ),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _vetName,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr('Veterinario (opzionale)'),
                      prefixIcon: const Icon(Icons.local_hospital_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _vetPhone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: tr('Telefono veterinario (fisso)'),
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _vetMobile,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: tr('Telefono veterinario (mobile/WhatsApp)'),
                      prefixIcon: const Icon(Icons.phone_android_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _scanVet,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(tr('Scansiona QR code')),
                  ),
                ],
              ),
              dark,
            ),
          ],
        );
      case 2:
        return ListView(
          children: [
            _card(
              Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/app_icon.png',
                      width: 120,
                      height: 120,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('Primo animale'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('Aggiungi il tuo primo animale per iniziare.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: dark ? Colors.white70 : Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              dark,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
