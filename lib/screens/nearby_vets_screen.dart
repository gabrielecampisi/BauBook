import 'dart:async';

import '../vet_tile_native.dart'
    if (dart.library.js_interop) '../vet_tile_web.dart';
import '../vet_location.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../appearance.dart';
import '../l10n.dart';
import '../regional_formats.dart';
import '../store.dart';
import '../vet_maps.dart';
import '../fnovi_directory.dart';
import '../utils.dart' show fmtDate;
import 'settings_layout.dart';

void openNearbyVets(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const NearbyVetsScreen()),
);

class NearbyVetsScreen extends StatefulWidget {
  const NearbyVetsScreen({super.key, this.locator, this.directory, this.maps});

  final FnoviDirectory? directory;
  final VetMaps? maps;

  /// Sostituisce geocoding/posizione (utile nei test senza rete).
  final Future<(double, double)> Function(String query, bool current)? locator;
  @override
  State<NearbyVetsScreen> createState() => _NearbyVetsScreenState();
}

class _NearbyVetsScreenState extends State<NearbyVetsScreen> {
  final _query = TextEditingController();
  final _mapAnchor = GlobalKey();
  late final _maps = widget.maps ?? VetMaps();
  late final _fnovi = widget.directory ?? FnoviDirectory();
  bool _fnoviReady = false, _fnoviUpdating = false, _fnoviChecking = false;
  bool _fnoviCheckFailed = false;
  DateTime? _fnoviNewDate;
  List<VetPlace> _osmPlaces = [];
  bool _busy = false, _saving = false, _locating = false, _inFlight = false;
  bool _mapInteracting = false, _searchStarted = false;
  int _fallbackZoom = 12;

  void _selectVet(VetPlace p) => showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      child: SingleChildScrollView(child: _card(p, closeOnAssign: true)),
    ),
  );
  Timer? _viewportDebounce;
  _VetViewport? _pendingArea, _area;
  int _generation = 0;
  (double, double)? _center;
  List<VetPlace> _places = [];
  String? _error;
  bool _permissionDenied = false;
  Future<void> _openUrl(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.error,
          content: Text(l10n.msgImpossibileAprireIlLink),
        ),
      );
    }
  }

  Future<void> _openMaps() async {
    final area = _area;
    if (area == null) return;
    final uris = vetMapSearchUris(
      term: l10n.msgVeterinario_506f84b5,
      lat: area.center.$1,
      lon: area.center.$2,
      latitudeSpan: area.north - area.south,
      longitudeSpan: area.east - area.west,
      zoom: area.zoom,
      platform: vetMapPlatform(),
    );
    for (final uri in uris) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.error,
          content: Text(l10n.msgImpossibileAprireIlLink),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadFnovi());
  }

  Future<void> _loadFnovi() async {
    try {
      await _fnovi.load();
    } catch (_) {
      // FNOVI is optional: OpenStreetMap remains usable.
    }
    if (!mounted) return;
    setState(() {
      _fnoviReady = true;
      _rebuildPlaces();
    });
    await _checkFnovi();
  }

  Future<void> _checkFnovi() async {
    if (!mounted || _fnoviChecking) return;
    setState(() {
      _fnoviChecking = true;
      _fnoviCheckFailed = false;
      _fnoviNewDate = null;
    });
    try {
      final date = await _fnovi.checkForUpdate();
      if (mounted) setState(() => _fnoviNewDate = date);
    } catch (_) {
      if (mounted) setState(() => _fnoviCheckFailed = true);
    } finally {
      if (mounted) setState(() => _fnoviChecking = false);
    }
  }

  void _rebuildPlaces() {
    final area = _area;
    if (area == null || area.radius > 50) {
      _places = [];
      return;
    }
    _places = mergeVetDirectories(
      _osmPlaces.where(area.contains).toList(),
      (_fnovi.current?.places ?? const <VetPlace>[]).where(area.contains),
      area.center.$1,
      area.center.$2,
    );
    if (_places.isNotEmpty) _error = null;
  }

  Future<void> _updateFnovi({bool importFile = false}) async {
    if (!_fnoviReady || _fnoviUpdating || _fnoviNewDate == null) return;
    setState(() => _fnoviUpdating = true);
    try {
      final bool changed;
      if (importFile) {
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['ov2'],
        );
        if (files.isEmpty || !mounted) return;
        changed = await _fnovi.importFile(await files.single.readAsBytes());
        if (!changed) throw const FormatException('Same FNOVI file');
      } else {
        changed = await _fnovi.update();
      }
      if (!mounted) return;
      setState(() {
        _fnoviNewDate = null;
        _rebuildPlaces();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.success,
          content: Text(changed ? l10n.fnoviUpdateSuccess : l10n.fnoviNoUpdate),
        ),
      );
      await _checkFnovi();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.error,
          content: Text(l10n.fnoviUpdateError),
        ),
      );
    } finally {
      if (mounted) setState(() => _fnoviUpdating = false);
    }
  }

  Widget _fnoviPanel() {
    final snapshot = _fnovi.current;
    final String date;
    if (snapshot == null) {
      date = _fnoviReady ? l10n.fnoviUnavailable : l10n.fnoviLoading;
    } else if (snapshot.modified != null) {
      date = '${l10n.fnoviUpdatedOn}: ${fmtDate(snapshot.modified!)}';
    } else {
      date = '${l10n.fnoviDownloadedOn}: ${fmtDate(snapshot.downloaded)}';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _openUrl(
                  Uri.parse(
                    'https://www.struttureveterinarie.it/?q=navigatori',
                  ),
                ),
                child: Text(
                  date,
                  style: BauDesign.body.copyWith(
                    fontSize: 12,
                    color: BauDesign.action,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
            if (_fnoviNewDate != null) ...[
              const SizedBox(width: 6),
              Flexible(
                child: TextButton(
                  onPressed: _fnoviUpdating ? null : () => _updateFnovi(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 40),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _fnoviUpdating
                              ? Icons.hourglass_top_rounded
                              : Icons.refresh_rounded,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _fnoviUpdating ? l10n.fnoviLoading : l10n.fnoviUpdate,
                          style: BauDesign.body.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_fnoviReady &&
            _fnoviNewDate == null &&
            (_fnoviChecking || _fnoviCheckFailed))
          Text(
            _fnoviChecking ? l10n.fnoviChecking : l10n.fnoviCheckFailed,
            style: BauDesign.body.copyWith(fontSize: 12),
          ),
        if (_fnoviNewDate != null) ...[
          const SizedBox(height: 6),
          Text(
            '${l10n.fnoviNewFile}: ${fmtDate(_fnoviNewDate!)}',
            style: BauDesign.body.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const SizedBox(height: 4),
          Text(
            l10n.fnoviManualHelp,
            style: BauDesign.body.copyWith(fontSize: 12),
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: _fnoviUpdating
                    ? null
                    : () => _openUrl(fnoviDownloadUri),
                child: Text(l10n.fnoviDownload),
              ),
              TextButton(
                onPressed: _fnoviUpdating
                    ? null
                    : () => _updateFnovi(importFile: true),
                child: Text(l10n.fnoviImport),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _viewportDebounce?.cancel();
    _query.dispose();
    _maps.dispose();
    _fnovi.dispose();
    super.dispose();
  }

  Future<void> _search({bool current = false}) async {
    if (_locating) return;
    final useCurrentLocation = current || _query.text.trim().isEmpty;
    _viewportDebounce?.cancel();
    _pendingArea = null;
    _generation++;
    FocusScope.of(context).unfocus();
    setState(() {
      _locating = true;
      _searchStarted = true;
      _busy = true;
      _area = null;
      _error = null;
      _permissionDenied = false;
      _center = null;
      _fallbackZoom = 12;
      _places = [];
      _osmPlaces = [];
    });
    try {
      final center = widget.locator != null
          ? await widget.locator!(_query.text, useCurrentLocation)
          : useCurrentLocation
          ? await currentVetLocation()
          : await _maps.locate(_query.text);
      if (!mounted) return;
      setState(() => _center = center);
      // Avvia la ricerca anche se il renderer nativo non emette subito idle.
      // I limiti reali della mappa sostituiscono quest'area appena disponibili.
      _viewportChanged(
        _VetViewport(
          center,
          15,
          12,
          (center.$1 - .135).clamp(-90.0, 90.0),
          (center.$1 + .135).clamp(-90.0, 90.0),
          center.$2 -
              .135 / math.cos(center.$1 * math.pi / 180).abs().clamp(.05, 1),
          center.$2 +
              .135 / math.cos(center.$1 * math.pi / 180).abs().clamp(.05, 1),
        ),
      );
      // La mappa è indipendente dalla disponibilità del servizio Overpass.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final mapContext = _mapAnchor.currentContext;
        if (mounted && mapContext != null) {
          Scrollable.ensureVisible(
            mapContext,
            duration: const Duration(milliseconds: 300),
            alignment: 0.05,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = tr(
            _center == null
                ? vetSearchErrorKey(e, byLocation: !useCurrentLocation)
                : 'Il servizio di ricerca veterinari è temporaneamente indisponibile. La mappa resta consultabile.',
          ),
        );
        _permissionDenied = useCurrentLocation && vetErrorIsPermission(e);
      }
    } finally {
      if (mounted) {
        setState(() {
          _locating = false;
          if (_center == null) _busy = false;
        });
      }
    }
  }

  void _viewportChanged(_VetViewport area) {
    if (!mounted || _center == null) return;
    _viewportDebounce?.cancel();
    final revision = ++_generation;
    _pendingArea = null;
    setState(() {
      _area = area;
      _osmPlaces = _osmPlaces.where(area.contains).toList();
      _error = area.radius > 50
          ? l10n.msgIngrandisciLaMappaPerCercareLeStrutture
          : null;
      _busy = area.radius <= 50;
      _rebuildPlaces();
    });
    if (area.radius > 50) {
      return;
    }
    _viewportDebounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || revision != _generation) return;
      _pendingArea = area;
      unawaited(_drainViewport());
    });
  }

  Future<void> _drainViewport() async {
    if (_inFlight || _pendingArea == null || !mounted) return;
    _inFlight = true;
    final area = _pendingArea!;
    _pendingArea = null;
    final revision = _generation;
    final (lat, lon) = area.center;
    List<VetPlace> osm = [];
    var osmFailed = false;
    void publish() {
      if (!mounted || revision != _generation) return;
      setState(() {
        if (!osmFailed) _osmPlaces = osm.where(area.contains).toList();
        _rebuildPlaces();
      });
    }

    try {
      await Future.wait([
        () async {
          try {
            osm = await _maps.nearby(lat, lon, area.radius);
          } catch (_) {
            osmFailed = true;
          }
          publish();
        }(),
      ]);
      if (mounted && revision == _generation && osmFailed && _places.isEmpty) {
        setState(
          () => _error = l10n.msgIlServizioDiRicercaVeterinariETemporaneamente,
        );
      }
    } catch (_) {
      if (mounted && revision == _generation && _places.isEmpty) {
        setState(
          () => _error = l10n.msgRicercaNonDisponibileVerificaLaLocalitaE,
        );
      }
    } finally {
      _inFlight = false;
      if (mounted && revision == _generation) setState(() => _busy = false);
      if (mounted && _pendingArea != null) unawaited(_drainViewport());
    }
  }

  Future<bool> _assign(VetPlace place) async {
    if (_saving || !place.canAssign) return false;
    final store = context.read<AppStore>();
    final name = place.name.isEmpty ? l10n.msgVeterinario : place.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.msgImpostaVeterinarioPerTutti),
        content: Text('$name\n${l10n.msgSostituireIDatiVeterinariDiTuttiGli}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.msgAnnulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.msgConferma),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _saving) return false;
    setState(() => _saving = true);
    try {
      await store.setVetForAll(
        name,
        place.phone,
        place.mobile,
        address: place.savedAddress,
      );
      await store.setDefaults(
        vetName: name,
        vetPhone: place.phone,
        vetMobile: place.mobile,
        vetAddress: place.savedAddress,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.success,
            content: Text(l10n.msgVeterinarioAggiornato),
          ),
        );
      }
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.msgSalvataggioNonRiuscito),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    return false;
  }

  Widget _info(IconData icon, String text, {bool bold = false}) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: BauPalette.of(context).surfaceTint(const Color(0xffe5f1fb)),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: BauDesign.action),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: BauDesign.body.copyWith(
                fontSize: 14.5,
                height: 1.25,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _card(VetPlace p, {bool closeOnAssign = false}) {
    final km = _center == null
        ? null
        : VetMaps.distance(
            (_area?.center ?? _center!).$1,
            (_area?.center ?? _center!).$2,
            p.lat,
            p.lon,
          );
    final hasMobile = p.mobile.isNotEmpty && p.mobile != p.phone;
    return BauPanel(
      padding: const EdgeInsets.all(14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BauPalette.of(context)
                      .surfaceTint(const Color(0xffdff2fd)),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.local_hospital_rounded,
                  color: BauDesign.action,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name.isEmpty ? l10n.msgVeterinario : p.name,
                      style: BauDesign.title.copyWith(fontSize: 17),
                    ),
                    if (p.fnovi)
                      Text(
                        p.isFnoviOnly ? 'FNOVI' : 'FNOVI · OpenStreetMap',
                        style: BauDesign.body.copyWith(
                          fontSize: 11,
                          color: BauDesign.action,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (km != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: BauDesign.action,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    RegionalFormats.current.distanceText(km),
                    style: BauDesign.body.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          _info(
            Icons.place_outlined,
            p.address.trim().isEmpty
                ? 'Lat. ${p.lat} · Long. ${p.lon}'
                : p.address,
          ),
          if (p.hours.isNotEmpty)
            _info(Icons.schedule, '${l10n.msgOrari}: ${p.hours}'),
          if (p.phone.isNotEmpty) _info(Icons.call_outlined, p.phone),
          if (hasMobile) _info(Icons.phone_android, p.mobile),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xffe6d9c5)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 4,
            children: [
              if (p.phone.isNotEmpty)
                _VetCardAction(
                  icon: Icons.call_rounded,
                  tooltip: l10n.msgChiama,
                  onTap: () => callVet(context, p.phone),
                ),
              if (hasMobile)
                _VetCardAction(
                  icon: Icons.phone_android_rounded,
                  tooltip: l10n.msgCellulare,
                  onTap: () => callVet(context, p.mobile),
                ),
              _VetCardAction(
                icon: Icons.directions_rounded,
                tooltip: l10n.msgNavigazione,
                onTap: () => openVetNavigation(context, p.destination),
              ),
              if (p.canAssign)
                _VetCardAction(
                  icon: Icons.pets_rounded,
                  tooltip: l10n.msgImpostaVeterinarioPerTutti,
                  primary: true,
                  onTap: _saving
                      ? null
                      : () async {
                          final ok = await _assign(p);
                          if (ok && closeOnAssign && mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.msgRicercaVeterinari,
    scrollPhysics: _mapInteracting
        ? const NeverScrollableScrollPhysics()
        : null,
    children: (width, scale) => [
      SettingsHero(
        asset: 'assets/muffin_mappa.webp',
        size: 138 * scale,
        visibleBottom: 0.993,
        child: BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.msgRicercaVeterinariEClinicheInZona,
                style: BauDesign.title,
              ),
              const SizedBox(height: 4),
              Text(l10n.msgSpostaOIngrandisciLaMappaIRisultati),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      enabled: !_locating,
                      onSubmitted: (_) => _search(),
                      decoration: InputDecoration(
                        labelText: l10n.msgLocalitaOCAP,
                        prefixIcon: const Icon(Icons.place),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MapActionButton(
                    tooltip: l10n.msgUsaLaMiaPosizione,
                    icon: Icons.my_location_rounded,
                    onTap: _locating ? null : () => _search(current: true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BauPrimaryButton(
                leading: _locating ? Icons.hourglass_top_rounded : Icons.search,
                label: l10n.msgCerca,
                onTap: _locating ? null : _search,
              ),
              _fnoviPanel(),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                decoration: BoxDecoration(
                  color: BauPalette.of(context)
                      .surfaceTint(const Color(0xffeaf5fd)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xffbfe3fb)),
                ),
                child: Text.rich(
                  TextSpan(
                    style: BauDesign.body.copyWith(fontSize: 13),
                    children: [
                      TextSpan(text: '${l10n.fnoviSourceInfo} '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: Semantics(
                          link: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _openUrl(
                              Uri.parse(
                                'https://www.openstreetmap.org/copyright',
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 6,
                              ),
                              child: Text(
                                '© OpenStreetMap contributors',
                                style: BauDesign.body.copyWith(
                                  fontSize: 10,
                                  color: BauDesign.action,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_error != null && _center == null)
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_error!),
              if (_permissionDenied &&
                  !kIsWeb &&
                  defaultTargetPlatform == TargetPlatform.iOS) ...[
                const SizedBox(height: 8),
                BauSecondaryButton(
                  icon: Icons.settings_outlined,
                  label: l10n.msgApriImpostazioni,
                  onTap: () => _openUrl(Uri.parse('app-settings:')),
                ),
              ],
            ],
          ),
        ),
      if (_searchStarted) ...[
        const SizedBox(height: 10),
        Semantics(
          container: true,
          hint: _area == null
              ? l10n.msgDisponibileQuandoLaRicercaIndividuaUnArea
              : null,
          child: BauSecondaryButton(
            icon: Icons.map_outlined,
            label: l10n.msgApriRicercaInMaps,
            onTap: _area == null ? null : _openMaps,
          ),
        ),
        if (_area == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.msgDisponibileQuandoLaRicercaIndividuaUnArea,
              textAlign: TextAlign.center,
              style: BauDesign.body.copyWith(fontSize: 12),
            ),
          ),
      ],
      if (_center != null) ...[
        const SizedBox(height: 10),
        KeyedSubtree(
          key: _mapAnchor,
          child: _VetMap(
            key: ValueKey(_center!),
            center: _center!,
            initialZoom: _fallbackZoom,
            places: _places,
            onViewport: _viewportChanged,
            onOpenLink: _openUrl,
            onInteraction: (active) {
              if (mounted && active != _mapInteracting) {
                setState(() => _mapInteracting = active);
              }
            },
            onSelect: _selectVet,
          ),
        ),
        if (_busy)
          BauPanel(
            child: Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.msgRicercaVeterinariInCorso)),
              ],
            ),
          )
        else if (_error != null || _places.isEmpty)
          BauPanel(
            child: Column(
              children: [
                Text(_error ?? l10n.msgNessunVeterinarioTrovato),
                if (_area != null && _area!.radius <= 50)
                  TextButton(
                    onPressed: () => _viewportChanged(_area!),
                    child: Text(l10n.msgCerca),
                  ),
              ],
            ),
          ),
        if (_places.isNotEmpty)
          SettingsAdaptiveRows(children: [for (final p in _places) _card(p)]),
      ],
    ],
  );
}

@visibleForTesting
Offset? vetMarkerOffset(Offset point, Offset origin, Size size, double world) {
  for (final shift in [0.0, -world, world]) {
    final o = Offset(point.dx + shift, point.dy) - origin;
    if (o.dx >= 0 && o.dx < size.width && o.dy >= 0 && o.dy < size.height) {
      return o;
    }
  }
  return null;
}

/// Rettangolo visibile in coordinate Web Mercator, con gestione antimeridiano.
class _VetViewport {
  const _VetViewport(
    this.center,
    this.radius,
    this.zoom,
    this.south,
    this.north,
    this.west,
    this.east,
  );
  final (double, double) center;
  final int radius, zoom;
  final double south, north, west, east;
  bool contains(VetPlace p) {
    final lon = p.lon;
    final within = [
      lon,
      lon - 360,
      lon + 360,
    ].any((x) => x >= west && x <= east);
    return p.lat >= south && p.lat <= north && within;
  }
}

class _VetMap extends StatefulWidget {
  const _VetMap({
    super.key,
    required this.center,
    this.initialZoom = 11,
    required this.places,
    required this.onViewport,
    required this.onInteraction,
    required this.onSelect,
    required this.onOpenLink,
  });
  final ValueChanged<Uri> onOpenLink;
  final (double, double) center;
  final int initialZoom;
  final List<VetPlace> places;
  final ValueChanged<_VetViewport> onViewport;
  final ValueChanged<bool> onInteraction;
  final ValueChanged<VetPlace> onSelect;
  @override
  State<_VetMap> createState() => _VetMapState();
}

class _VetMapState extends State<_VetMap> {
  late int zoom;
  late Offset center;
  Size? _viewportSize;
  int _gestureStartZoom = 11;
  bool _moved = false;
  Timer? _motionDebounce;
  final _pointers = <int>{};
  double get world => 256.0 * (1 << zoom);
  Offset project(double lat, double lon) {
    final s = math.sin(lat.clamp(-85.0511, 85.0511) * math.pi / 180);
    return Offset(
      (lon + 180) / 360 * world,
      (.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * world,
    );
  }

  @override
  void initState() {
    super.initState();
    zoom = widget.initialZoom.clamp(3, 18);
    center = project(widget.center.$1, widget.center.$2);
  }

  /// Posizione del marker nella vista, considerando la mappa ripetuta
  /// orizzontalmente (antimeridiano). Null se fuori dall'area visibile.
  Offset? markerOffset(VetPlace p, Offset origin, Size size) =>
      vetMarkerOffset(project(p.lat, p.lon), origin, size, world);

  (double, double) unproject(Offset p) {
    final lon = p.dx / world * 360 - 180;
    final n = math.pi * (1 - 2 * p.dy / world);
    final lat = (2 * math.atan(math.exp(n)) - math.pi / 2) * 180 / math.pi;
    return (lat, lon);
  }

  void emitViewport() {
    final size = _viewportSize;
    if (size == null || !mounted) return;
    final p = unproject(center);
    final tl = unproject(center - Offset(size.width / 2, size.height / 2));
    final br = unproject(center + Offset(size.width / 2, size.height / 2));
    final radius = [
      VetMaps.distance(p.$1, p.$2, tl.$1, tl.$2),
      VetMaps.distance(p.$1, p.$2, br.$1, br.$2),
    ].reduce(math.max).ceil().clamp(1, 20000);
    widget.onViewport(
      _VetViewport(p, radius, zoom, br.$1, tl.$1, tl.$2, br.$2),
    );
  }

  void _finishMovement() {
    _motionDebounce?.cancel();
    if (_moved) {
      _moved = false;
      emitViewport();
    }
  }

  void _queueMovement() {
    _moved = true;
    _motionDebounce?.cancel();
    _motionDebounce = Timer(const Duration(milliseconds: 350), _finishMovement);
  }

  void _pointerEnded(int id) {
    _pointers.remove(id);
    if (_pointers.isEmpty) {
      _finishMovement();
      widget.onInteraction(false);
    }
  }

  @override
  void dispose() {
    _motionDebounce?.cancel();
    super.dispose();
  }

  void changeZoom(int delta, {bool emit = true}) {
    final old = world;
    final next = (zoom + delta).clamp(3, 18);
    if (next == zoom) return;
    setState(() {
      zoom = next;
      center = center * (world / old);
    });
    if (emit) emitViewport();
  }

  @override
  Widget build(BuildContext context) => BauPanel(
    padding: const EdgeInsets.all(6),
    child: SizedBox(
      height: 340,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = Size(box.maxWidth, box.maxHeight);
            if (_viewportSize != size) {
              _viewportSize = size;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) emitViewport();
              });
            }
            final origin = center - Offset(box.maxWidth / 2, box.maxHeight / 2);
            final count = 1 << zoom;
            return Listener(
              onPointerDown: (event) {
                _pointers.add(event.pointer);
                widget.onInteraction(true);
              },
              onPointerUp: (event) => _pointerEnded(event.pointer),
              onPointerCancel: (event) => _pointerEnded(event.pointer),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (_) {
                  _gestureStartZoom = zoom;
                  _moved = false;
                },
                onScaleUpdate: (d) {
                  if (d.focalPointDelta != Offset.zero) {
                    _queueMovement();
                    setState(
                      () => center = Offset(
                        (center.dx - d.focalPointDelta.dx) % world,
                        (center.dy - d.focalPointDelta.dy).clamp(0, world),
                      ),
                    );
                  }
                  if (d.pointerCount > 1 && d.scale > 0) {
                    final target =
                        (_gestureStartZoom +
                                (math.log(d.scale) / math.ln2).round())
                            .clamp(3, 18);
                    if (target != zoom) {
                      _queueMovement();
                      changeZoom(target - zoom, emit: false);
                    }
                  }
                },
                onScaleEnd: (_) => _finishMovement(),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Color(0xffe6eef0)),
                    ),
                    for (
                      int x = (origin.dx / 256).floor();
                      x <= ((origin.dx + box.maxWidth) / 256).floor();
                      x++
                    )
                      for (
                        int y = (origin.dy / 256).floor();
                        y <= ((origin.dy + box.maxHeight) / 256).floor();
                        y++
                      )
                        if (y >= 0 && y < count)
                          Positioned(
                            left: x * 256 - origin.dx,
                            top: y * 256 - origin.dy,
                            width: 256,
                            height: 256,
                            child: _Tile(
                              key: ValueKey('$zoom/${x % count}/$y'),
                              z: zoom,
                              x: x % count,
                              y: y,
                            ),
                          ),
                    for (final p in widget.places)
                      if (markerOffset(p, origin, box.biggest) case final o?)
                        Positioned(
                          left: o.dx - 18,
                          top: o.dy - 34,
                          child: IconButton(
                            tooltip: p.name.isEmpty
                                ? l10n.msgVeterinario
                                : p.name,
                            onPressed: () => widget.onSelect(p),
                            icon: const Icon(
                              Icons.location_on,
                              color: Colors.red,
                              size: 32,
                            ),
                          ),
                        ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Column(
                        children: [
                          _MapActionButton(
                            tooltip: '+',
                            icon: Icons.add_rounded,
                            onTap: () => changeZoom(1),
                          ),
                          const SizedBox(height: 6),
                          _MapActionButton(
                            tooltip: '−',
                            icon: Icons.remove_rounded,
                            onTap: () => changeZoom(-1),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Material(
                        color: Colors.white,
                        child: InkWell(
                          onTap: () => widget.onOpenLink(
                            Uri.parse(
                              'https://www.openstreetmap.org/copyright',
                            ),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Text(
                              '© OpenStreetMap contributors',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Tile extends StatefulWidget {
  const _Tile({super.key, required this.z, required this.x, required this.y});
  final int z, x, y;
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  late final Future<Uint8List> bytes = loadVetTile(
    widget.z,
    widget.x,
    widget.y,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: bytes,
    builder: (context, snapshot) => snapshot.hasData
        ? Image.memory(snapshot.data!, fit: BoxFit.fill)
        : const ColoredBox(color: Color(0xffe6eef0)),
  );
}

/// Azioni mappa compatte, con lo stesso stile del pulsante GPS.
class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff29bafa), Color(0xff176abb), Color(0xff07539d)],
            ),
            border: Border.all(color: Colors.white, width: 2.5),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BauDesign.shadow],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Icon(icon, color: Colors.white, size: 25),
          ),
        ),
      ),
    ),
  );
}

/// Compact, individually labelled actions; the touch target stays accessible.
class _VetCardAction extends StatelessWidget {
  const _VetCardAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    icon: Icon(icon, size: 22),
    style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: primary ? Colors.white : BauPalette.of(context).accent,
      backgroundColor: primary
          ? BauPalette.of(context).accent
          : BauPalette.of(context).surfaceTint(const Color(0xffe5f1fb)),
      disabledBackgroundColor: const Color(0xffe3e3e3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
