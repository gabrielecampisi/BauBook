import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../family/family_account.dart';
import '../l10n.dart';
import 'family_info_screen.dart';
import 'family_group_screen.dart';
import 'settings_layout.dart';

const _googleTesterKey = String.fromEnvironment('BAUBOOK_GOOGLE_TEST_KEY');
const _authOrigin =
    'https://baubook-family-f42-auth-test.gabriele-campisi.workers.dev';
bool get _googleTestEnabled =>
    familyPreviewEnabled &&
    kDebugMode &&
    !kIsWeb &&
    [
      TargetPlatform.android,
      TargetPlatform.iOS,
    ].contains(defaultTargetPlatform) &&
    RegExp(r'^[a-f0-9]{64}$').hasMatch(_googleTesterKey);

/// Google account test UI; no subscriptions or real Family data endpoints.
class FamilyAccountScreen extends StatefulWidget {
  const FamilyAccountScreen({super.key});
  @override
  State<FamilyAccountScreen> createState() => _FamilyAccountScreenState();
}

class _FamilyAccountScreenState extends State<FamilyAccountScreen> {
  FamilyAccountController? _account;
  String? _message, _diagnostic;
  bool _waiting = false, _error = false, _cancelled = false;
  @override
  void initState() {
    super.initState();
    if (_googleTestEnabled) {
      final uri = Uri.parse(_authOrigin);
      _account = FamilyAccountController(
        FamilyAuthClient(uri, testerKey: _googleTesterKey),
        NativeFamilySessionVault(uri),
      );
      unawaited(_restore());
    }
  }

  void _reportError(String stage, Object error) {
    final diagnostic = '$stage: ${familyAccountDiagnostic(error)}';
    // Test build only; never print exception text, URLs or credentials.
    if (kDebugMode) debugPrint('BauBookFamilyAuth $diagnostic');
    if (!mounted) return;
    setState(() {
      _message = l10n.familyGoogleError;
      _diagnostic = diagnostic;
      _error = true;
    });
  }

  Future<void> _restore() async {
    try {
      await _account!.restore();
      if (mounted) {
        setState(() {
          _message = null;
          _diagnostic = null;
          _error = false;
        });
      }
    } catch (error) {
      _reportError('RESTORE', error);
    }
  }

  Future<void> _login() async {
    setState(() {
      _waiting = true;
      _message = null;
      _diagnostic = null;
      _error = false;
      _cancelled = false;
    });
    try {
      final ok = await _account!.signInGoogleBrowser(
        (url) => launchUrl(url, mode: LaunchMode.externalApplication),
        cancelled: () => _cancelled || !mounted,
        canPoll: () =>
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      );
      if (mounted && !ok) setState(() => _message = l10n.familyGoogleCancelled);
    } catch (error) {
      _reportError('LOGIN', error);
    } finally {
      if (mounted) setState(() => _waiting = false);
    }
  }

  Future<void> _logout() async {
    try {
      await _account!.signOut();
      if (mounted) {
        setState(() {
          _message = null;
          _diagnostic = null;
          _error = false;
        });
      }
    } catch (error) {
      _reportError('LOGOUT', error);
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    _account?.dispose();
    super.dispose();
  }

  Widget _controls(FamilyAccountController a) => ListenableBuilder(
    listenable: a,
    builder: (context, _) => BauPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.familyGoogleTestNotice, style: BauDesign.body),
          const SizedBox(height: 12),
          if (a.accountId != null) ...[
            Text(l10n.familyGoogleConnected, style: BauDesign.title),
            const SizedBox(height: 12),
            BauPrimaryButton(
              label: l10n.familyGroupTitle,
              onTap: a.busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FamilyGroupScreen(account: a),
                      ),
                    ),
              leading: Icons.groups_outlined,
            ),
            const SizedBox(height: 8),
            BauPrimaryButton(
              label: l10n.familyGoogleLogout,
              onTap: a.busy ? null : _logout,
              busy: a.busy,
            ),
          ] else if (_waiting) ...[
            Text(l10n.familyGoogleWaiting, style: BauDesign.body),
            const SizedBox(height: 10),
            const Center(child: CircularProgressIndicator()),
            TextButton(
              onPressed: () => setState(() => _cancelled = true),
              child: Text(l10n.msgAnnulla),
            ),
          ] else if (a.busy) ...[
            const Center(child: CircularProgressIndicator()),
          ] else if (_error) ...[
            BauPrimaryButton(label: l10n.familyGoogleRetry, onTap: _restore),
            TextButton(
              onPressed: _logout,
              child: Text(l10n.familyGoogleLogout),
            ),
          ] else
            BauPrimaryButton(
              key: const ValueKey('family-google-test-login'),
              label: l10n.familyGoogleTest,
              leading: Icons.login,
              onTap: _login,
            ),
          if (_diagnostic != null) ...[
            const SizedBox(height: 10),
            Text(_diagnostic!, style: BauDesign.body, softWrap: true),
          ],
          if (_message != null) ...[
            const SizedBox(height: 10),
            Text(_message!, style: BauDesign.body),
          ],
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.familyAccountTitle,
    children: (width, scale) => [
      SettingsHero(
        asset: 'assets/muffin_family.webp',
        size: 150 * scale,
        visibleBottom: .99,
        child: BauPanel(
          color: FamilyInfoScreen.lavender,
          stitch: FamilyInfoScreen.stitch,
          child: Column(
            children: [
              const Icon(
                Icons.account_circle_outlined,
                color: FamilyInfoScreen.violet,
                size: 38,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.familyAccountIntro,
                textAlign: TextAlign.center,
                style: BauDesign.title,
              ),
              if (_account == null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.familyAccountPending,
                  textAlign: TextAlign.center,
                  style: BauDesign.body,
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (_account != null) ...[
        _controls(_account!),
        const SizedBox(height: 12),
      ],
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.familyAccountProviders, style: BauDesign.body),
            const SizedBox(height: 12),
            const Divider(),
            Text(l10n.familyAccountDrive, style: BauDesign.body),
          ],
        ),
      ),
    ],
  );
}
