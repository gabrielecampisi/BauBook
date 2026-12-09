import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../changelog.dart';
import '../l10n.dart';
import '../theme.dart';
import 'backup_screen.dart';
import 'useful_contacts_screen.dart';

/// Pagina di download: la Release lascia scegliere la variante adatta al telefono.
const appDownloadUrl =
    'https://github.com/gabrielecampisi/BauBook/releases/latest';

/// Impostazioni a pagina intera, aperte dal menu della Home.
Future<void> showMoreSheet(BuildContext context) => Navigator.push<void>(
  context,
  MaterialPageRoute(builder: (_) => const _MoreSheet()),
);

/// Pagina donazioni: sceglie il regalo e apre PayPal nel browser esterno.
Future<void> openDonation(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const _DonationScreen()),
);

Future<void> _payPal(BuildContext context, [String amount = '']) async {
  final uri = Uri.parse(
    'https://www.paypal.me/gabrielecampisi74${amount.isEmpty ? '' : '/${amount}EUR'}',
  );
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('Impossibile aprire PayPal'))));
  }
}

class _DonationScreen extends StatefulWidget {
  const _DonationScreen();

  @override
  State<_DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<_DonationScreen> {
  static const _gifts = [
    ('1 biscotto', '0.99', '0,99 €', 'assets/donation_cookie_one.webp'),
    ('2 biscotti', '1.99', '1,99 €', 'assets/donation_cookie_two.webp'),
    (
      'Una scatola di biscotti',
      '4.99',
      '4,99 €',
      'assets/donation_cookie_box.webp',
    ),
  ];
  int? _selected;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BauDesign.sky,
    body: Stack(
      children: [
        const Positioned.fill(child: BauBackdrop()),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) {
              final width = viewport.maxWidth.clamp(0.0, 620.0);
              final scale = (width / 390).clamp(.85, 1.45);
              final pad = 10.0 * scale;
              final heroSize = (width * .34).clamp(110.0, 204.0);
              final stacked =
                  width < 300 ||
                  MediaQuery.textScalerOf(context).scale(14) > 20;
              return Center(
                child: SizedBox(
                  width: width,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 30),
                    children: [
                      Row(
                        children: [
                          const BauBackButton(),
                          const SizedBox(width: 8),
                          Expanded(child: BauTitle(tr('Sostieni BauBook'))),
                          const SizedBox(width: 52),
                        ],
                      ),
                      SizedBox(height: 5 * scale),
                      Stack(
                        alignment: Alignment.topCenter,
                        clipBehavior: Clip.none,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: heroSize * .97),
                            child: BauPanel(
                              key: const ValueKey('donation-message-panel'),
                              color: const Color(0xffc2edff),
                              stitch: const Color(0xff279ddc),
                              radius: 27 * scale,
                              padding: EdgeInsets.fromLTRB(
                                17 * scale,
                                16 * scale,
                                17 * scale,
                                14 * scale,
                              ),
                              child: Text(
                                tr(
                                  'Ciao! Sono Muffin! BauBook è nata dall\'amore per gli animali e voglio che rimanga gratuita e senza pubblicità. Se ti va, puoi regalarmi un biscottino! Prometto di non mangiarli tutti insieme... forse!',
                                ),
                                textAlign: TextAlign.center,
                                style: BauDesign.body.copyWith(
                                  fontSize: 16 * scale,
                                  color: BauDesign.ink,
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            child: IgnorePointer(
                              child: Image.asset(
                                'assets/muffin_donazioni.webp',
                                width: heroSize,
                                height: heroSize,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8 * scale),
                      BauPanel(
                        color: const Color(0xffffefd3),
                        stitch: const Color(0xffed971f),
                        radius: 26 * scale,
                        padding: EdgeInsets.all(10 * scale),
                        child: Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 4 * scale,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: const Color(0xfff6ad00),
                                    size: 23 * scale,
                                  ),
                                  Expanded(
                                    child: Text(
                                      tr('Scegli il tuo biscotto per Muffin'),
                                      textAlign: TextAlign.center,
                                      style: BauDesign.title.copyWith(
                                        fontSize: 17.5 * scale,
                                        fontWeight: FontWeight.w800,
                                        height: 1.12,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: const Color(0xfff6ad00),
                                    size: 23 * scale,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 7 * scale),
                            if (stacked)
                              for (var i = 0; i < _gifts.length; i++)
                                Padding(
                                  padding: EdgeInsets.only(bottom: 6 * scale),
                                  child: _giftCard(i, scale, compact: true),
                                )
                            else
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var i = 0; i < _gifts.length; i++) ...[
                                      if (i > 0) SizedBox(width: 6 * scale),
                                      Expanded(child: _giftCard(i, scale)),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: 10 * scale),
                      BauPrimaryButton(
                        key: const ValueKey('donation-paypal'),
                        label: tr('Regala un biscotto a Muffin'),
                        leading: Icons.card_giftcard_rounded,
                        trailing: Icons.arrow_forward_rounded,
                        onTap: () => _payPal(
                          context,
                          _selected == null ? '' : _gifts[_selected!].$2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _giftCard(int index, double scale, {bool compact = false}) {
    final gift = _gifts[index];
    final selected = _selected == index;
    final picture = Image.asset(
      gift.$4,
      height: 57 * scale,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => SizedBox(
        height: 57 * scale,
        child: Center(
          child: Icon(
            [
              Icons.cookie_outlined,
              Icons.bakery_dining_outlined,
              Icons.card_giftcard,
            ][index],
            color: BauDesign.brown,
            size: 38 * scale,
          ),
        ),
      ),
    );
    final title = Text(
      tr(gift.$1),
      textAlign: TextAlign.center,
      style: BauDesign.title.copyWith(
        fontSize: 13.5 * scale,
        fontWeight: FontWeight.w800,
        height: 1.12,
      ),
    );
    final radio = Icon(
      selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      color: const Color(0xff0071dc),
      size: 22 * scale,
    );
    final price = Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff00b9f1), Color(0xff0062ce)],
        ),
        border: Border.all(color: Colors.white, width: 2),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33004a85),
            blurRadius: 2,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(horizontal: 6 * scale, vertical: 3 * scale),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          gift.$3,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15 * scale,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('donation-gift-$index'),
          borderRadius: BorderRadius.circular(18 * scale),
          onTap: () => setState(() => _selected = selected ? null : index),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18 * scale),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: selected
                    ? const [Color(0xffe6f8ff), Color(0xffd0eaff)]
                    : const [Color(0xfffff9ed), Color(0xfffbe9c8)],
              ),
              border: Border.all(
                color: selected ? BauDesign.action : const Color(0xffd79940),
                width: selected ? 2 : 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x308b551a),
                  blurRadius: 3,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            padding: EdgeInsets.all(5 * scale),
            child: compact
                ? Row(
                    children: [
                      SizedBox(width: 65 * scale, child: picture),
                      SizedBox(width: 5 * scale),
                      Expanded(child: title),
                      radio,
                      SizedBox(width: 4 * scale),
                      price,
                    ],
                  )
                : Column(
                    children: [
                      picture,
                      SizedBox(height: 4 * scale),
                      Expanded(child: Center(child: title)),
                      SizedBox(height: 5 * scale),
                      radio,
                      SizedBox(height: 4 * scale),
                      price,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Popup con la cronologia delle versioni.
Future<void> showChangelogDialog(BuildContext context) => showDialog(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Row(
      children: [
        const Icon(Icons.new_releases_outlined, size: 20, color: Pal.blue),
        const SizedBox(width: 8),
        Expanded(child: Text(tr('Novità'))),
      ],
    ),
    content: SizedBox(
      width: double.maxFinite,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final r in changelog) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'v${r.version}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Pal.navy,
                    ),
                  ),
                ),
                Text(
                  r.date,
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final line in r.changes)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '•  ',
                      style: TextStyle(fontSize: 12.5, color: Pal.blue),
                    ),
                    Expanded(
                      child: Text(
                        line,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(tr('Chiudi')),
      ),
    ],
  ),
);

class _MoreSheet extends StatelessWidget {
  const _MoreSheet();

  Future<void> _shareLink(BuildContext context) async {
    await SharePlus.instance.share(
      ShareParams(
        text:
            '${tr('BauBook, il libretto sanitario per i tuoi animali')}: $appDownloadUrl',
        subject: 'BauBook',
      ),
    );
  }

  Future<void> _openPage(BuildContext context) async {
    final ok = await launchUrl(
      Uri.parse(appDownloadUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('Impossibile aprire il link'))));
    }
  }

  Future<void> _showShare(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: BauDesign.cream,
      title: Text(tr('Condividi app'), style: BauDesign.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(
                'Inquadra il codice con un altro telefono per scaricare BauBook.',
              ),
              textAlign: TextAlign.center,
              style: BauDesign.body,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Pal.line),
              ),
              child: SizedBox(
                width: 176,
                height: 176,
                child: QrImageView(
                  data: appDownloadUrl,
                  size: 176,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _shareLink(context),
              icon: const Icon(Icons.ios_share, size: 19),
              label: Text(tr('Condividi link')),
            ),
            OutlinedButton.icon(
              onPressed: () => _openPage(context),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(tr('Apri pagina')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Chiudi')),
        ),
      ],
    ),
  );

  // Come nel precedente pannello Altro, la destinazione torna alla Home.
  void _openScreen(BuildContext context, Widget page) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BauDesign.sky,
    body: Stack(
      children: [
        const Positioned.fill(child: BauBackdrop()),
        const Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _SettingsDecoration()),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) {
              final width = viewport.maxWidth.clamp(0.0, 620.0).toDouble();
              final pad = width < 390 ? 10.0 : 13.0;
              final heroSize = (width * .40).clamp(112.0, 242.0);
              return Center(
                child: SizedBox(
                  width: width,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(pad, 4, pad, 64),
                    children: [
                      _SettingsHeader(onBack: () => Navigator.pop(context)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // La sagoma rimane a destra del pulsante Indietro.
                          const SizedBox(width: 50),
                          SizedBox(
                            width: heroSize,
                            height: heroSize,
                            child: Transform.translate(
                              // Compensa il margine trasparente del PNG per
                              // far poggiare le zampe sul primo pannello.
                              offset: Offset(0, heroSize * .01),
                              child: Image.asset(
                                'assets/muffin_impostazioni.webp',
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: 12,
                                right: 6,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    tr('Personalizza BauBook come preferisci!'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: (width * .047).clamp(
                                        16.0,
                                        29.0,
                                      ),
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      color: const Color(0xff0752ae),
                                      shadows: const [
                                        Shadow(
                                          color: Colors.white,
                                          offset: Offset(0, 1),
                                          blurRadius: 2,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const SizedBox(
                                    height: 37,
                                    width: double.infinity,
                                    child: CustomPaint(
                                      painter: _HeartFlourish(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      _SettingsTile(
                        key: const ValueKey('settings-first-panel'),
                        icon: Icons.share,
                        colors: const [Color(0xff33d3ff), Color(0xff0070d5)],
                        title: tr("Condividi l'app"),
                        subtitle: tr('Consiglia BauBook ai tuoi amici'),
                        onTap: () => _showShare(context),
                      ),
                      _SettingsTile(
                        icon: Icons.cloud_sync,
                        colors: const [Color(0xff75e58a), Color(0xff009b70)],
                        title: tr('Backup e ripristino'),
                        subtitle: tr('Salva o ripristina dati e foto.'),
                        onTap: () => _openScreen(context, const BackupScreen()),
                      ),
                      _SettingsTile(
                        icon: Icons.cookie,
                        colors: const [Color(0xffffdf54), Color(0xffefa307)],
                        iconColor: const Color(0xff93500c),
                        title: tr('Regala un biscotto a Muffin'),
                        subtitle: tr('Sostieni lo sviluppo di BauBook'),
                        heart: true,
                        onTap: () =>
                            _openScreen(context, const _DonationScreen()),
                      ),
                      _SettingsTile(
                        icon: Icons.contacts_outlined,
                        colors: const [Color(0xffaa8df9), Color(0xff6542b7)],
                        title: tr('Contatti Utili'),
                        subtitle: tr(
                          'Veterinari, toelettatori, pensioni e numeri di emergenza.',
                        ),
                        onTap: () =>
                            _openScreen(context, const UsefulContactsScreen()),
                      ),
                      _SettingsTile(
                        icon: Icons.new_releases_outlined,
                        colors: const [Color(0xff38c7ff), Color(0xff1178d0)],
                        title: tr('Novità'),
                        subtitle: tr('Versioni e cambiamenti di BauBook'),
                        version: 'v$appVersion',
                        onTap: () {
                          final nav = Navigator.of(context);
                          nav.pop();
                          showChangelogDialog(nav.context);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// Titolo crema trapuntato e ritorno tondo, come nel riferimento.
class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      BauBackButton(onTap: onBack),
      const SizedBox(width: 8),
      Expanded(child: BauTitle(tr('Impostazioni'))),
      const SizedBox(width: 52),
    ],
  );
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    super.key,
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = Colors.white,
    this.heart = false,
    this.version,
  });

  final IconData icon;
  final List<Color> colors;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconColor;
  final bool heart;
  final String? version;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: BauPanel(
      color: const Color(0xfffff1d8),
      stitch: const Color(0xffd5a267),
      radius: 23,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: colors,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .8),
                      width: 1.6,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x465b3513),
                        blurRadius: 4,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: colors.last.withValues(alpha: .6),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Icon(
                        icon,
                        size: 32,
                        color: iconColor,
                        shadows: const [
                          Shadow(
                            color: Color(0x66314156),
                            offset: Offset(0, 2),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: title,
                          children: [
                            if (heart)
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: Icon(
                                    Icons.favorite_border,
                                    color: Color(0xffe63040),
                                    size: 20,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        style: BauDesign.title.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xff4a5262),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      if (version != null)
                        Text(
                          version!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Pal.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                BauChevron(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Cuore e tratto dorato sotto il messaggio, puramente decorativi.
class _HeartFlourish extends CustomPainter {
  const _HeartFlourish();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = Path()
      ..moveTo(w * .05, h * .88)
      ..cubicTo(w * .31, h * .42, w * .67, h * 1.03, w * .86, h * .69)
      ..cubicTo(w * .70, h * .33, w * .77, 0, w * .86, h * .27)
      ..cubicTo(w * .95, 0, w * 1.06, h * .31, w * .86, h * .69);
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xffd18c00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xffffd331)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Onda blu e cuore dorato del template, limitati alla pagina Impostazioni.
class _SettingsDecoration extends CustomPainter {
  const _SettingsDecoration();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x5032b5ff), Color(0x0044c4fc), Color(0x6041c5ff)],
        ).createShader(rect),
    );
    // Sostituisce l'onda standard in fondo alla sola pagina Impostazioni.
    // La sfumatura evita una seconda cresta e un secondo cuore sovrapposti.
    final footer = Rect.fromLTRB(0, h * .79, w, h);
    canvas.drawRect(
      footer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x008ed5f6), Color(0xff8ed5f6), Color(0xff8ed5f6)],
          stops: [0, .22, 1],
        ).createShader(footer),
    );
    final crest = Path()
      ..moveTo(0, h * .932)
      ..cubicTo(w * .18, h * .855, w * .27, h * .963, w * .50, h * .943)
      ..cubicTo(w * .73, h * .89, w * .78, h * .86, w, h * .936);
    final wave = Path.from(crest)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff27a8f4), Color(0xff0872ce)],
        ).createShader(Rect.fromLTRB(0, h * .86, w, h)),
    );
    canvas.drawPath(
      crest,
      Paint()
        ..color = const Color(0xffe4faff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    for (final m in crest.computeMetrics()) {
      for (double d = 0; d < m.length; d += 11) {
        canvas.drawPath(
          m.extractPath(d, d + 6),
          Paint()
            ..color = const Color(0xff91dcff)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    final cx = w / 2;
    final cy = h * .932;
    final heart = Path()
      ..moveTo(w * .29, h * .933)
      ..quadraticBezierTo(w * .43, h * .971, cx, cy)
      ..cubicTo(cx - 36, cy - 22, cx - 18, cy - 49, cx, cy - 31)
      ..cubicTo(cx + 18, cy - 49, cx + 36, cy - 22, cx, cy)
      ..quadraticBezierTo(w * .57, h * .956, w * .71, h * .918);
    canvas.drawPath(
      heart,
      Paint()
        ..color = const Color(0xffd18c00)
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      heart,
      Paint()
        ..color = const Color(0xffffd331)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    // Impronte decorative sul bordo inferiore.
    for (final x in [.12, .29, .70, .83, .95]) {
      final center = Offset(w * x, h * .973);
      final paint = Paint()..color = const Color(0xffa5e1ff);
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 17, height: 13),
        paint,
      );
      for (final toe in [
        (-10.0, -9.0),
        (-4.0, -14.0),
        (4.0, -14.0),
        (10.0, -9.0),
      ]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: center + Offset(toe.$1, toe.$2),
            width: 5.5,
            height: 8,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
