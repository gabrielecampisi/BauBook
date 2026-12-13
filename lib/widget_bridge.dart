import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'appearance.dart';
import 'premium_purchases.dart';
import 'store.dart';
import 'widget_snapshot.dart';

class WidgetBridge extends ChangeNotifier {
  WidgetBridge._();
  static final instance = WidgetBridge._();
  static const channel = MethodChannel('it.baubook.app/widgets');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Dettagli visibili nei widget per impostazione predefinita; l'utente può
  /// spegnerli da Impostazioni → BauBook Plus → Widget.
  bool details = true;
  String? animalId;
  bool available = false;
  AppStore? _store;
  SharedPreferences? _prefs;
  Timer? _timer;
  int _revision = 0;
  String? _lastPublished;
  Future<void> _pending = Future.value();
  void Function(String, String?, String?)? onAction;

  Future<void> initialize(AppStore store) async {
    if (!supported || _store != null) return;
    _store = store;
    _prefs = await SharedPreferences.getInstance();
    details = _prefs!.getBool('widget_details_v1') ?? true;
    animalId = _prefs!.getString('widget_animal_v1');
    store.addListener(schedule);
    PremiumPurchases.instance.addListener(schedule);
    channel.setMethodCallHandler((call) async {
      if (call.method == 'openAction') _dispatch(call.arguments);
    });
    try {
      _dispatch(await channel.invokeMethod<dynamic>('takeAction'));
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
    schedule();
  }

  void _dispatch(dynamic value) {
    if (value is! Map) return;
    final action = value['action'];
    if (action is String && WidgetSnapshot.actions.contains(action)) {
      onAction?.call(
        action,
        value['animal'] is String ? value['animal'] as String : null,
        value['entry'] is String ? value['entry'] as String : null,
      );
    }
  }

  Future<void> setOptions({
    required bool showDetails,
    required String? selected,
  }) async {
    details = showDetails;
    animalId = selected;
    notifyListeners();
    schedule();
    await _prefs?.setBool('widget_details_v1', details);
    if (selected == null) {
      await _prefs?.remove('widget_animal_v1');
    } else {
      await _prefs?.setString('widget_animal_v1', selected);
    }
  }

  void schedule() {
    if (!supported || _store == null) return;
    _revision++;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 120), () {
      final revision = _revision;
      _pending = _pending
          .then((_) => _publish(revision))
          .catchError((Object _) {});
    });
  }

  Future<void> _publish(int revision) async {
    if (revision != _revision) return;
    final store = _store!;
    final enabled = PremiumPurchases.instance.plusAccess;
    final selected = store.dogs.any((d) => d.id == animalId) ? animalId : null;
    final photos = <String, String>{};
    if (enabled && details) {
      for (final dog
          in store.dogs
              .where((d) => selected == null || d.id == selected)
              .take(20)) {
        final path = dog.photoPath;
        if (path == null) continue;
        try {
          final file = File(path);
          if (!await file.exists() || await file.length() > 8 * 1024 * 1024) {
            continue;
          }
          final photo = await compute(_thumbnail, await file.readAsBytes());
          if (photo != null) photos[dog.id] = photo;
        } catch (_) {}
      }
    }
    if (revision != _revision) return;
    final snapshot = WidgetSnapshot.build(
      enabled: enabled,
      animals: store.dogs,
      palette: enabled ? store.appearance.palette : BauPalette.baseline,
      details: details,
      selectedId: selected,
      now: DateTime.now(),
      photos: photos,
    );
    final encoded = jsonEncode(snapshot);
    if (_lastPublished == encoded) return;
    try {
      final ok = await channel.invokeMethod<bool>('publish', encoded);
      if (ok == true) _lastPublished = encoded;
      if (available != (ok == true)) {
        available = ok == true;
        notifyListeners();
      }
    } on MissingPluginException catch (_) {
    } on PlatformException catch (_) {}
  }
}

String? _thumbnail(Uint8List bytes) {
  final photo = img.decodeImage(bytes);
  if (photo == null) return null;
  return base64Encode(
    img.encodeJpg(img.copyResizeCropSquare(photo, size: 80), quality: 75),
  );
}
