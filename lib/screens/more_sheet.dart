import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../external_links.dart';
import '../app_share_links.dart';

import '../bau_design.dart';
import '../appearance.dart';
import '../changelog.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../theme.dart';
import 'backup_screen.dart';
import 'plus_info_screen.dart';
import 'premium_screen.dart';
import 'family_info_screen.dart';
import 'settings_layout.dart';
import 'stickers_screen.dart';
import 'useful_contacts_screen.dart';
import 'nearby_vets_screen.dart';
import 'language_selector.dart';
import 'muffin_content_screen.dart';
import 'vet_promo_screen.dart';

export '../app_share_links.dart';

const _deviceChannel = MethodChannel('it.baubook.app/device');

/// Vero solo su iPhone (idioma `.phone` letto dal canale nativo iOS); su
/// iPad, altre piattaforme o in caso di errore resta falso.
Future<bool> isIPhone() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return false;
  try {
    return await _deviceChannel.invokeMethod<bool>('isPhone') ?? false;
  } catch (_) {
    return false;
  }
}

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
  await openExternalLink(
    context,
    uri,
    errorMessage: l10n.msgImpossibileAprirePayPal,
  );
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
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.msgSostieniBauBook,
    children: (width, scale) {
      final heroSize = (width * .34).clamp(110.0, 204.0);
      final stacked =
          width < 330 || MediaQuery.textScalerOf(context).scale(14) > 18;
      return [
        SettingsHero(
          asset: 'assets/muffin_donazioni.webp',
          size: heroSize,
          visibleBottom: .989,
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
              l10n.msgCiaoSonoMuffinBauBookENataDall,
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
        SizedBox(height: 8 * scale),
        BauPanel(
          color: const Color(0xffffefd3),
          stitch: const Color(0xffed971f),
          radius: 26 * scale,
          padding: EdgeInsets.all(10 * scale),
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 4 * scale),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: const Color(0xfff6ad00),
                      size: 23 * scale,
                    ),
                    Expanded(
                      child: Text(
                        l10n.msgScegliIlTuoBiscottoPerMuffin,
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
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
          label: l10n.msgRegalaUnBiscottoAMuffin,
          leading: Icons.card_giftcard_rounded,
          trailing: Icons.arrow_forward_rounded,
          onTap: () =>
              _payPal(context, _selected == null ? '' : _gifts[_selected!].$2),
        ),
      ];
    },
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
        gradient: BauPalette.of(context).actionGradient(
          const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff00b9f1), Color(0xff0062ce)],
          ),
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
                colors: BauPalette.of(context).original
                    ? (selected
                          ? const [Color(0xffe6f8ff), Color(0xffd0eaff)]
                          : const [Color(0xfffff9ed), Color(0xfffbe9c8)])
                    : [
                        BauPalette.of(context).panel,
                        selected
                            ? BauPalette.of(context).surfaceTint(Colors.white)
                            : BauPalette.of(context).panel,
                      ],
              ),
              border: Border.all(
                color: selected
                    ? BauPalette.of(context).accent
                    : BauPalette.of(context).outline(const Color(0xffd79940)),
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
                      SizedBox(width: 6 * scale),
                      SizedBox(
                        width: 82 * scale,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            radio,
                            SizedBox(height: 4 * scale),
                            price,
                          ],
                        ),
                      ),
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
        Expanded(child: Text(l10n.msgNovita)),
      ],
    ),
    content: SizedBox(
      width: BauDesign.maxWidth,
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
                Flexible(
                  child: Text(
                    r.date,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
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
        child: Text(l10n.msgChiudi),
      ),
    ],
  ),
);

class _MoreSheet extends StatelessWidget {
  const _MoreSheet();

  Future<void> _showShare(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => const ShareAppDialog(),
  );

  // Le sottopagine si aprono sopra le Impostazioni: il chevron indietro
  // riporta qui, non alla Home.
  void _openScreen(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _setConfirmExit(BuildContext context, bool value) async {
    try {
      await context.read<AppStore>().setConfirmExit(value);
    } catch (error) {
      if (context.mounted) showSaveError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) {
      final purchases = PremiumPurchases.instance;
      final confirmExit = context.watch<AppStore>().confirmExit;
      return SettingsPageLayout(
        title: l10n.msgImpostazioni,
        children: (width, scale) => [
          SettingsHero(
            asset: 'assets/muffin_impostazioni.webp',
            size: 138 * scale,
            visibleBottom: .99,
            child: BauPanel(
              key: const ValueKey('settings-hero-panel'),
              color: const Color(0xffdff2fd),
              stitch: const Color(0xff7fbbe0),
              radius: 23 * scale,
              padding: EdgeInsets.all(14 * scale),
              child: Text(
                l10n.msgQuiTroviAltreFunzionalitaELeImpostazioni,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(
                  fontSize: 15 * scale,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: BauDesign.brown,
                ),
              ),
            ),
          ),
          SizedBox(height: 10 * scale),
          SettingsAdaptiveRows(
            children: [
              _SettingsTile(
                scale: scale,
                key: const ValueKey('settings-first-panel'),
                icon: Icons.language,
                colors: const [Color(0xffa18af3), Color(0xff6147b8)],
                title: l10n.msgLingua,
                subtitle: languageLabel(
                  context.watch<AppStore>().languagePreference,
                ),
                onTap: () => chooseLanguage(context),
              ),
              _SettingsTile(
                scale: scale,
                key: const ValueKey('settings-share'),
                icon: Icons.share,
                colors: const [Color(0xff36b6ed), Color(0xff0872bd)],
                title: l10n.msgCondividiLApp,
                subtitle: l10n.msgConsigliaBauBookAiTuoiAmici,
                onTap: () => _showShare(context),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.cookie,
                colors: const [Color(0xffffc8dc), Color(0xffe88fae)],
                iconColor: const Color(0xff814213),
                title: l10n.msgRegalaUnBiscottoAMuffin,
                subtitle: l10n.msgSostieniLoSviluppoDiBauBook,
                heart: true,
                onTap: () => _openScreen(context, const _DonationScreen()),
              ),
              _SettingsTile(
                scale: scale,
                key: const ValueKey('settings-plus'),
                icon: Icons.star_outline,
                colors: const [Color(0xffffe879), Color(0xffe6ab16)],
                iconColor: const Color(0xff704500),
                title: l10n.homePlusTitle,
                subtitle: purchases.owned
                    ? l10n.premiumOwned
                    : plusMenuVisible
                    ? (plusPreview
                          ? l10n.plusWebPreview
                          : l10n.premiumTestNotice)
                    : plusAndroidOnly
                    ? l10n.plusAvailableAndroidOnly
                    : !storeSupported
                    ? l10n.premiumOnlyMobile
                    : l10n.plusInfoSettingsSubtitle,
                // Con Plus attivo la voce apre subito le funzioni; senza
                // acquisto apre la pagina informativa.
                onTap: () => _openScreen(
                  context,
                  purchases.plusAccess
                      ? const PremiumScreen()
                      : const PlusInfoScreen(),
                ),
              ),
              if (familyPreviewEnabled)
                _SettingsTile(
                  scale: scale,
                  key: const ValueKey('settings-family'),
                  icon: Icons.groups_rounded,
                  colors: const [Color(0xffb393ed), Color(0xff7546a9)],
                  title: 'BauBook Family',
                  subtitle: l10n.familyPreviewLabel,
                  onTap: () => _openScreen(context, const FamilyInfoScreen()),
                ),
              _SettingsTile(
                scale: scale,
                icon: Icons.cloud_sync,
                colors: const [Color(0xff50ceb8), Color(0xff087f77)],
                title: l10n.msgBackupERipristino,
                subtitle: l10n.msgSalvaORipristinaDatiEFoto,
                onTap: () => _openScreen(context, const BackupScreen()),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.location_on_rounded,
                colors: const [Color(0xff649df0), Color(0xff315bb8)],
                title: l10n.msgRicercaVeterinari,
                subtitle: l10n.msgRicercaVeterinariEClinicheInZona,
                onTap: () => _openScreen(context, const NearbyVetsScreen()),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.contacts_outlined,
                colors: const [Color(0xffc38cdd), Color(0xff843c9b)],
                title: l10n.msgContattiUtili,
                subtitle:
                    l10n.msgVeterinariToelettatoriPensioniENumeriDiEmergenza,
                onTap: () => _openScreen(context, const UsefulContactsScreen()),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.emoji_emotions_outlined,
                colors: const [Color(0xfff47f93), Color(0xffc64668)],
                title: l10n.msgStickerDiMuffin,
                subtitle: l10n.msgPortaMuffinNelleTueConversazioni,
                onTap: () => _openScreen(context, const StickersScreen()),
              ),
              _SettingsTile(
                scale: scale,
                key: const ValueKey('settings-vet-promo'),
                icon: Icons.medical_services_outlined,
                colors: const [Color(0xff62c77c), Color(0xff19834a)],
                title: l10n.vetPromoTitle,
                subtitle: l10n.vetPromoInvite,
                onTap: () => _openScreen(context, const VetPromoScreen()),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.lightbulb_outline,
                colors: const [Color(0xfff7c653), Color(0xffd48a16)],
                title: l10n.muffinPreferences,
                subtitle: l10n.muffinPreferencesSubtitle,
                onTap: () =>
                    _openScreen(context, const MuffinPreferencesScreen()),
              ),
              _SettingsSwitchTile(
                scale: scale,
                key: const ValueKey('settings-confirm-exit'),
                icon: Icons.exit_to_app_rounded,
                colors: const [Color(0xfff6a57f), Color(0xffc95f2b)],
                title: l10n.msgConfermaUscita,
                subtitle: l10n.msgConfermaUscitaSubtitle,
                value: confirmExit,
                onChanged: (value) => _setConfirmExit(context, value),
              ),
              _SettingsTile(
                scale: scale,
                icon: Icons.new_releases_outlined,
                colors: const [Color(0xff50b4db), Color(0xff226b9e)],
                title: l10n.msgNovita,
                subtitle: l10n.msgVersioniECambiamentiDiBauBook,
                version: 'v$appVersion',
                onTap: () => showChangelogDialog(context),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    super.key,
    required this.scale,
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final double scale;
  final IconData icon;
  final List<Color> colors;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 7 * scale),
    child: BauPanel(
      color: const Color(0xfffff1d8),
      stitch: const Color(0xffd5a267),
      radius: 23 * scale,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          13 * scale,
          9 * scale,
          8 * scale,
          9 * scale,
        ),
        child: Row(
          children: [
            Container(
              width: 50 * scale,
              height: 50 * scale,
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
              child: Icon(
                icon,
                size: 30 * scale,
                color: Colors.white,
                shadows: const [
                  Shadow(
                    color: Color(0x66314156),
                    offset: Offset(0, 2),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
            SizedBox(width: 10 * scale),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: BauDesign.title.copyWith(
                      fontSize: 19 * scale,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: const Color(0xff4a5262),
                      fontSize: 13.5 * scale,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    super.key,
    required this.scale,
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = Colors.white,
    this.heart = false,
    this.version,
  });

  final double scale;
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
    padding: EdgeInsets.only(bottom: 7 * scale),
    child: BauPanel(
      color: const Color(0xfffff1d8),
      stitch: const Color(0xffd5a267),
      radius: 23 * scale,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(
            BauPalette.of(context).corner(23 * scale) - 2,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              13 * scale,
              9 * scale,
              10 * scale,
              9 * scale,
            ),
            child: Row(
              children: [
                Container(
                  width: 50 * scale,
                  height: 50 * scale,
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
                        size: 30 * scale,
                        color: iconColor,
                        shadows: const [
                          Shadow(
                            color: Color(0x66314156),
                            offset: Offset(0, 2),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                      if (heart)
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Icon(
                            Icons.favorite,
                            color: const Color(0xffe63040),
                            size: 15 * scale,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: 10 * scale),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: BauDesign.title.copyWith(
                          fontSize: 19 * scale,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: const Color(0xff4a5262),
                          fontSize: 13.5 * scale,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      if (version != null)
                        Text(
                          version!,
                          style: TextStyle(
                            fontSize: 11 * scale,
                            color: Pal.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                BauChevron(size: 26 * scale),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _shareUrl(String url, String message) {
  final text = message.trim().isEmpty
      ? l10n.msgBauBookIlLibrettoSanitarioPerITuoi
      : message.trim();
  return SharePlus.instance.share(
    ShareParams(
      text: text.contains(url) ? text : '$text: $url',
      subject: 'BauBook',
    ),
  );
}

Future<void> _openUrl(BuildContext context, String url) async {
  await openExternalLink(context, Uri.parse(url));
}

/// Dialog «Condividi app»: QR e link Play Store; su iOS anche la versione di test.
class ShareAppDialog extends StatefulWidget {
  const ShareAppDialog({super.key});

  @override
  State<ShareAppDialog> createState() => _ShareAppDialogState();
}

class _ShareAppDialogState extends State<ShareAppDialog> {
  late final Future<bool> _iphone = isIPhone();
  late final TextEditingController _message;

  @override
  void initState() {
    super.initState();
    _message = TextEditingController(
      text: l10n.msgBauBookIlLibrettoSanitarioPerITuoi,
    );
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Widget _qr(BuildContext context, String url, String label) {
    final side = (MediaQuery.sizeOf(context).width - 164).clamp(72.0, 176.0);
    return Semantics(
      label: '${l10n.msgCodiceQR}: $label',
      image: true,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Pal.line),
        ),
        child: SizedBox(
          width: side,
          height: side,
          child: QrImageView(
            key: ValueKey('qr-$url'),
            data: url,
            backgroundColor: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buttons(BuildContext context, String url) => Row(
    children: [
      Expanded(
        child: FilledButton.icon(
          onPressed: () => _shareUrl(url, _message.text),
          icon: const Icon(Icons.ios_share, size: 19),
          label: Text(l10n.msgCondividiLink),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: FilledButton.icon(
          onPressed: () => _openUrl(context, url),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(l10n.msgApriPagina),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _iphone,
    initialData: false,
    builder: (context, snap) => _dialog(context, snap.data ?? false),
  );

  Widget _dialog(BuildContext context, bool ios) {
    return AlertDialog(
      backgroundColor: BauDesign.cream,
      title: Text(l10n.msgCondividiApp, style: BauDesign.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.msgInquadraIlCodiceConUnAltroTelefono,
              textAlign: TextAlign.center,
              style: BauDesign.body,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('share-message'),
              controller: _message,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.msgMessaggioDaCondividere,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            _qr(context, appDownloadUrl, 'Google Play'),
            const SizedBox(height: 12),
            _buttons(context, appDownloadUrl),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('share-vet-promo'),
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute(builder: (_) => const VetPromoScreen()),
                );
              },
              icon: const Icon(Icons.medical_services_outlined),
              label: Text(l10n.vetPromoTitle),
            ),
            if (ios) ...[
              const SizedBox(height: 18),
              Text(
                l10n.msgVersioneProvvisoriaDiTest,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _qr(context, iosTestUrl, l10n.msgVersioneProvvisoriaDiTest),
              const SizedBox(height: 12),
              _buttons(context, iosTestUrl),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.msgChiudi),
        ),
      ],
    );
  }
}
