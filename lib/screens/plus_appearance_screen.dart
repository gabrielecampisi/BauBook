import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../appearance.dart';
import '../appearance_wallpaper.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../theme.dart';
import 'appearance_color_picker.dart';
import 'settings_layout.dart';

class PlusAppearanceScreen extends StatelessWidget {
  const PlusAppearanceScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => PremiumPurchases.instance.plusAccess
        ? const _AppearanceEditor()
        : SettingsPageLayout(
            title: l10n.plusAppearanceTitle,
            children: (_, _) => [
              BauPanel(child: Text(l10n.plusAccessRequired)),
            ],
          ),
  );
}

String _presetName(String id) => switch (id) {
  'original' => l10n.appearanceOriginal,
  'forest' => l10n.appearanceForest,
  'ocean' => l10n.appearanceOcean,
  'sunset' => l10n.appearanceSunset,
  'lavender' => l10n.appearanceLavender,
  'sand' => l10n.appearanceSand,
  'midnight' => l10n.appearanceMidnight,
  _ => id,
};

String _patternName(BauPattern pattern) => switch (pattern) {
  BauPattern.original => l10n.appearancePatternOriginal,
  BauPattern.none => l10n.appearancePatternNone,
  BauPattern.paws => l10n.appearancePatternPaws,
  BauPattern.puppies => l10n.appearancePatternPuppies,
  BauPattern.kittens => l10n.appearancePatternKittens,
  BauPattern.hearts => l10n.appearancePatternHearts,
  BauPattern.bones => l10n.appearancePatternBones,
  BauPattern.stars => l10n.appearancePatternStars,
  BauPattern.dots => l10n.appearancePatternDots,
  BauPattern.stripes => l10n.appearancePatternStripes,
  BauPattern.diamonds => l10n.appearancePatternDiamonds,
  BauPattern.bubbles => l10n.appearancePatternBubbles,
  BauPattern.leaves => l10n.appearancePatternLeaves,
  BauPattern.waves => l10n.appearancePatternWaves,
};

class _AppearanceEditor extends StatefulWidget {
  const _AppearanceEditor();
  @override
  State<_AppearanceEditor> createState() => _AppearanceEditorState();
}

class _AppearanceEditorState extends State<_AppearanceEditor> {
  final _background = TextEditingController();
  final _panel = TextEditingController();
  final _secondaryPanel = TextEditingController();
  final _accent = TextEditingController();
  final _name = TextEditingController();
  late String _source;
  late BauPalette _lastPreview;
  double _radius = 26, _shadow = 1;
  BauWallpaper? _wallpaper;
  double _wallpaperStrength = .85;
  BauBackground _mode = BauBackground.watercolor;
  BauPattern _pattern = BauPattern.original;
  bool _busy = false;
  int _styleRevision = 0;
  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  static Color? _parse(String s) {
    final v = s.trim();
    return RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(v)
        ? Color(0xff000000 | int.parse(v.replaceFirst('#', ''), radix: 16))
        : null;
  }

  @override
  void initState() {
    super.initState();
    final state = context.read<AppStore>().appearance;
    _load(
      state.selected,
      state.palette,
      state.custom.containsKey(state.selected) ? state.selected : '',
    );
  }

  @override
  void dispose() {
    for (final c in [_background, _panel, _secondaryPanel, _accent, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(String id, BauPalette p, String name) {
    _source = id;
    _lastPreview = p;
    _background.text = _hex(p.background);
    _panel.text = _hex(p.panel);
    _secondaryPanel.text = _hex(p.secondaryPanel);
    _accent.text = _hex(p.accent);
    _radius = p.radius;
    _shadow = p.shadow;
    _mode = p.mode;
    _pattern = p.pattern;
    _wallpaper = p.wallpaper;
    _wallpaperStrength = p.wallpaperStrength;
    _name.text = name;
  }

  BauPalette? get _candidate {
    final bg = _parse(_background.text),
        panel = _parse(_panel.text),
        secondaryPanel = _parse(_secondaryPanel.text),
        accent = _parse(_accent.text);
    if (bg == null ||
        panel == null ||
        secondaryPanel == null ||
        accent == null) {
      return null;
    }
    final p = BauPalette(
      background: bg,
      panel: panel,
      secondaryPanel: secondaryPanel,
      accent: accent,
      radius: _radius,
      shadow: _shadow,
      mode: _mode,
      pattern: _pattern,
      wallpaper: _mode == BauBackground.image ? _wallpaper : null,
      wallpaperStrength: _wallpaperStrength,
    );
    return p;
  }

  BauPalette? get _draft {
    final candidate = _candidate;
    return candidate != null && candidate.readable ? candidate : null;
  }

  Future<void> _pickWallpaper() async {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _busy = true);
    try {
      final chosen = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 90,
      );
      if (chosen == null || !mounted) return;
      if (await chosen.length() > BauWallpaper.maxInputBytes) {
        throw const FormatException();
      }
      final encoded = await compute(
        prepareBauWallpaper,
        await chosen.readAsBytes(),
      );
      final wallpaper = BauWallpaper.fromEncoded(encoded);
      if (wallpaper == null) throw const FormatException();
      if (mounted && PremiumPurchases.instance.plusAccess) {
        setState(() {
          _wallpaper = wallpaper;
          _mode = BauBackground.image;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.appearanceWallpaperError),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _styleRevision++;
        });
      }
    }
  }

  Future<void> _persist(BauAppearance next) async {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().setAppearance(next);
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _saveCustom(BauAppearance current) {
    final p = _draft, name = _name.text.trim();
    if (p == null ||
        !BauAppearance.validName(name) ||
        (current.custom.containsKey(name) && name != _source) ||
        (!current.custom.containsKey(name) && current.custom.length >= 30)) {
      return;
    }
    final next = BauAppearance(
      selected: name,
      custom: {...current.custom, name: p},
    );
    if (!next.withinWallpaperBudget) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.warning,
          content: Text(l10n.appearanceWallpaperLimit),
        ),
      );
      return;
    }
    _persist(next).then((_) {
      if (mounted && context.read<AppStore>().appearance.selected == name) {
        setState(() => _source = name);
      }
    });
  }

  Future<void> _import() async {
    var pasted = '';
    final raw = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.appearanceImport),
        content: TextField(
          onChanged: (value) => pasted = value,
          maxLines: 5,
          decoration: InputDecoration(hintText: l10n.appearancePaste),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(l10n.msgAnnulla),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, pasted),
            child: Text(l10n.appearanceImport),
          ),
        ],
      ),
    );
    if (!mounted || raw == null) return;
    try {
      if (raw.length > BauWallpaper.maxEncodedLength + 4096) {
        throw const FormatException();
      }
      final palette = BauPalette.fromJson(jsonDecode(raw));
      if (palette == null) throw const FormatException();
      setState(() => _load('', palette, ''));
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.error,
          content: Text(l10n.appearanceInvalid),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStore>().appearance;
    final options = {...BauPalette.presets, ...state.custom};
    final selected = options.containsKey(_source) ? _source : null;
    final candidate = _candidate;
    final draft = candidate != null && candidate.readable ? candidate : null;
    // While typing an incomplete hex value retain the last preview. A valid
    // but low-contrast colour is displayed with a warning, never resetting
    // the other fields to the preset. Saving still requires readable colours.
    if (candidate != null) _lastPreview = candidate;
    final preview = _lastPreview;
    final isUneditedOriginal =
        _source == 'original' &&
        draft != null &&
        jsonEncode(draft.toJson()) == jsonEncode(BauPalette.baseline.toJson());
    final name = _name.text.trim();
    final validName =
        BauAppearance.validName(name) &&
        (!state.custom.containsKey(name) || name == _source) &&
        (state.custom.length < 30 || state.custom.containsKey(name));
    return SettingsPageLayout(
      title: l10n.plusAppearanceTitle,
      children: (_, _) => [
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.appearanceThemes, style: BauDesign.title),
              Text(l10n.appearanceActive(_presetName(state.selected))),
              const SizedBox(height: 8),
              for (final e in options.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _load(
                              e.key,
                              e.value,
                              state.custom.containsKey(e.key) ? e.key : '',
                            ),
                          ),
                    child: Row(
                      children: [
                        Icon(
                          selected == e.key
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_presetName(e.key)),
                              Text(
                                _patternName(e.value.pattern),
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        _ThemeThumbnail(palette: e.value),
                        if (state.selected == e.key)
                          const Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Icon(Icons.check, size: 18),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              BauPrimaryButton(
                label: l10n.appearanceApply,
                onTap: _busy || selected == null
                    ? null
                    : () => _persist(
                        BauAppearance(selected: selected, custom: state.custom),
                      ),
              ),
              if (state.custom.containsKey(_source))
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final removed = _source;
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: Text(l10n.appearanceDelete),
                              content: Text(removed),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c, false),
                                  child: Text(l10n.msgAnnulla),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(c, true),
                                  child: Text(l10n.msgElimina),
                                ),
                              ],
                            ),
                          );
                          if (yes != true || !context.mounted || !mounted) {
                            return;
                          }
                          final latest = context.read<AppStore>().appearance;
                          final custom = {...latest.custom}..remove(removed);
                          await _persist(
                            BauAppearance(
                              selected: latest.selected == removed
                                  ? 'original'
                                  : latest.selected,
                              custom: custom,
                            ),
                          );
                          if (mounted &&
                              context.mounted &&
                              !context
                                  .read<AppStore>()
                                  .appearance
                                  .custom
                                  .containsKey(removed)) {
                            setState(
                              () => _load('original', BauPalette.baseline, ''),
                            );
                          }
                        },
                  child: Text(l10n.appearanceDelete),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.appearancePreview, style: BauDesign.title),
              const SizedBox(height: 8),
              Theme(
                data: buildTheme(
                  false,
                  palette: isUneditedOriginal ? BauPalette.baseline : preview,
                ),
                child: const IgnorePointer(child: _ThemePreview()),
              ),
              const SizedBox(height: 8),
              Text(l10n.appearanceEdit, style: BauDesign.title),
              _colorField(l10n.appearanceBackground, _background, [
                for (final p in BauPalette.presets.values) p.background,
              ]),
              _colorField(l10n.appearancePanel, _panel, [
                for (final p in BauPalette.presets.values) p.panel,
              ]),
              _colorField(l10n.appearanceSecondaryPanel, _secondaryPanel, [
                for (final p in BauPalette.presets.values) p.secondaryPanel,
              ]),
              _colorField(l10n.appearanceAccent, _accent, [
                for (final p in BauPalette.presets.values) p.accent,
              ]),
              DropdownButtonFormField<BauBackground>(
                initialValue: _mode,
                key: ValueKey((_mode, _styleRevision)),
                decoration: InputDecoration(
                  labelText: l10n.appearanceBackgroundStyle,
                ),
                items: [
                  for (final m in BauBackground.values)
                    DropdownMenuItem(
                      value: m,
                      child: Text(switch (m) {
                        BauBackground.watercolor => l10n.appearanceWatercolor,
                        BauBackground.gradient => l10n.appearanceGradient,
                        BauBackground.solid => l10n.appearanceSolid,
                        BauBackground.image => l10n.appearanceWallpaper,
                      }),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (m) {
                        if (m == BauBackground.image && _wallpaper == null) {
                          _pickWallpaper();
                        } else if (m != null) {
                          setState(() => _mode = m);
                        }
                      },
              ),
              const SizedBox(height: 8),
              BauSecondaryButton(
                label: l10n.appearanceChooseWallpaper,
                icon: Icons.wallpaper,
                onTap: _busy ? null : _pickWallpaper,
              ),
              if (_wallpaper != null && _mode == BauBackground.image) ...[
                Text(
                  l10n.appearanceWallpaperNote,
                  style: BauDesign.body.copyWith(fontSize: 13),
                ),
                Text(
                  '${l10n.appearanceWallpaperIntensity}: ${(_wallpaperStrength * 100).round()}%',
                ),
                Slider(
                  value: _wallpaperStrength,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _wallpaperStrength = value),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _wallpaper = null;
                          _mode = BauBackground.watercolor;
                        }),
                  child: Text(l10n.appearanceRemoveWallpaper),
                ),
              ],
              const SizedBox(height: 8),
              DropdownButtonFormField<BauPattern>(
                initialValue: _pattern,
                key: ValueKey(_pattern),
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.appearancePattern),
                items: [
                  for (final pattern in BauPattern.values)
                    DropdownMenuItem(
                      value: pattern,
                      child: Text(_patternName(pattern)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (pattern) {
                        if (pattern != null) setState(() => _pattern = pattern);
                      },
              ),
              const SizedBox(height: 8),
              Text('${l10n.appearanceCorners}: ${_radius.round()}'),
              Slider(
                value: _radius,
                min: 12,
                max: 36,
                divisions: 12,
                onChanged: _busy ? null : (v) => setState(() => _radius = v),
              ),
              Text('${l10n.appearanceShadow}: ${(_shadow * 100).round()}%'),
              Slider(
                value: _shadow,
                min: 0,
                max: 1,
                divisions: 10,
                onChanged: _busy ? null : (v) => setState(() => _shadow = v),
              ),
              if (draft == null)
                Text(
                  l10n.appearanceInvalid,
                  style: const TextStyle(color: Pal.red),
                ),
              TextField(
                controller: _name,
                maxLength: 40,
                enabled: !_busy,
                decoration: InputDecoration(
                  labelText: l10n.appearanceName,
                  errorText: name.isNotEmpty && !validName
                      ? l10n.appearanceNameInvalid
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              BauPrimaryButton(
                label: l10n.appearanceSave,
                onTap: _busy || draft == null || !validName
                    ? null
                    : () => _saveCustom(state),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: _busy || draft == null
                        ? null
                        : () async {
                            try {
                              await Clipboard.setData(
                                ClipboardData(text: jsonEncode(draft.toJson())),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  muffinToast(
                                    kind: BauToastKind.success,
                                    content: Text(l10n.appearanceCopied),
                                  ),
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                showSaveError(context, error);
                              }
                            }
                          },
                    child: Text(
                      draft?.wallpaper != null
                          ? l10n.appearanceExportWallpaper
                          : l10n.appearanceExport,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _import,
                    child: Text(l10n.appearanceImport),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _load('original', BauPalette.baseline, ''),
                          ),
                    child: Text(l10n.appearanceReset),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _colorField(
    String label,
    TextEditingController controller,
    List<Color> colors,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          enabled: !_busy,
          decoration: InputDecoration(
            labelText: label,
            hintText: '#RRGGBB',
            suffixIcon: IconButton(
              tooltip: l10n.appearanceChooseColor,
              onPressed: _busy
                  ? null
                  : () async {
                      final picked = await showDialog<Color>(
                        context: context,
                        builder: (_) => AppearanceColorPicker(
                          initialColor: _parse(controller.text) ?? colors.first,
                          label: label,
                        ),
                      );
                      if (picked != null &&
                          mounted &&
                          !_busy &&
                          PremiumPurchases.instance.plusAccess) {
                        setState(() => controller.text = _hex(picked));
                      }
                    },
              icon: const Icon(Icons.color_lens_outlined),
            ),
            errorText: _parse(controller.text) == null
                ? l10n.appearanceInvalid
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in colors)
              Semantics(
                button: true,
                label: '$label ${_hex(c)}',
                child: InkWell(
                  onTap: _busy
                      ? null
                      : () => setState(() => controller.text = _hex(c)),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black45,
                        width: _parse(controller.text) == c ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Miniature of the real backdrop and its three independent surface colors.
class _ThemeThumbnail extends StatelessWidget {
  const _ThemeThumbnail({required this.palette});
  final BauPalette palette;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: 84,
        height: 56,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 192,
            height: 128,
            child: Theme(
              data: Theme.of(context).copyWith(extensions: [palette]),
              child: Stack(
                children: [
                  const Positioned.fill(child: BauBackdrop()),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    right: 10,
                    child: Row(
                      children: [
                        for (final color in [
                          palette.panel,
                          palette.secondaryPanel,
                          palette.accent,
                        ])
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              height: 22,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: palette.seam,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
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

class _ThemePreview extends StatelessWidget {
  const _ThemePreview();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Stack(
      children: [
        const Positioned.fill(child: BauBackdrop()),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              const BauTitle('BauBook'),
              Image.asset(
                'assets/muffin_home.webp',
                height: 105,
                fit: BoxFit.contain,
              ),
              BauPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.appearancePanel, style: BauDesign.title),
                    const SizedBox(height: 8),
                    BauPrimaryButton(label: l10n.msgSalva, onTap: () => {}),
                    const SizedBox(height: 4),
                    BauSecondaryButton(
                      label: l10n.msgAnnulla,
                      onTap: () => {},
                      icon: Icons.arrow_back,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              BauPanel(
                color: const Color(0xffdff2fd),
                stitch: const Color(0xff7fbbe0),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: BauPalette.of(context).accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.appearanceSecondaryPanel,
                        style: BauDesign.title,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
