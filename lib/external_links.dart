import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bau_design.dart';
import 'l10n.dart';

/// Opens an external app; both false and platform failures produce feedback.
Future<void> openExternalLink(
  BuildContext context,
  Uri uri, {
  String? errorMessage,
}) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Plugins can throw when the device has no compatible handler.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    muffinToast(
      kind: BauToastKind.error,
      content: Text(errorMessage ?? l10n.msgImpossibileAprireIlLink),
    ),
  );
}
