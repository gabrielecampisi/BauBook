import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../muffin_content.dart';
import '../muffin_content_assets.dart';
import '../store.dart';
import 'settings_layout.dart';

class HomeMuffinContent extends StatefulWidget {
  const HomeMuffinContent({super.key});

  @override
  State<HomeMuffinContent> createState() => _HomeMuffinContentState();
}

class _HomeMuffinContentState extends State<HomeMuffinContent>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  Future<List<MuffinContent>> _catalog = MuffinContent.load();
  final _random = Random();
  String? _selected;
  final Set<String> _seen = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _selected = null);
    }
  }

  MuffinContent _pick(List<MuffinContent> options, AppStore store) {
    final existing = options.where((item) => item.id == _selected).firstOrNull;
    if (existing != null) return existing;
    final last = store.muffinLastContentId;
    if (last != null) _seen.add(last);
    final unseen = options.where((item) => !_seen.contains(item.id)).toList();
    if (unseen.isEmpty) {
      _seen.clear();
      unseen.addAll(options.where((item) => item.id != last));
      if (unseen.isEmpty) unseen.addAll(options);
    }
    final item = unseen[_random.nextInt(unseen.length)];
    _selected = item.id;
    _seen.add(item.id);
    store.rememberMuffinContent(item.id);
    return item;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final store = context.watch<AppStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (store.muffinCuriositiesEnabled)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: FutureBuilder<List<MuffinContent>>(
              future: _catalog,
              builder: (context, snapshot) {
                final options = snapshot.data
                    ?.where((c) => MuffinTopics.includes(c, store.muffinTopics))
                    .toList();
                if (options == null) {
                  return snapshot.hasError
                      ? BauPanel(
                          child: Column(
                            children: [
                              Text(l10n.muffinUnavailable),
                              TextButton(
                                onPressed: () => setState(
                                  () => _catalog = MuffinContent.load(),
                                ),
                                child: Text(l10n.muffinRetry),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink();
                }
                if (options.isEmpty) return const SizedBox.shrink();
                final item = _pick(options, store);
                return BauPanel(
                  key: const ValueKey('muffin-curiosity-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Image.asset(
                            MuffinContentAssets.curiosita,
                            width: 85,
                            height: 85,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.muffinCuriosities,
                              style: BauDesign.title,
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.muffinPreferences,
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MuffinPreferencesScreen(),
                              ),
                            ),
                            icon: const Icon(
                              Icons.settings_outlined,
                              color: BauDesign.action,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.isMyth ? l10n.muffinMyth : l10n.muffinCuriosity,
                        style: BauDesign.title.copyWith(
                          color: BauDesign.action,
                          fontSize: 17,
                        ),
                      ),
                      if (item.isMyth) ...[
                        const SizedBox(height: 6),
                        Text(
                          item.text('false'),
                          style: BauDesign.body.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(item.text('fact'), style: BauDesign.body),
                      if (!item.verified)
                        const _UnverifiedNotice()
                      else if (item.vetReview)
                        const _VetNotice(),
                      _SourceLink(item: item),
                      BauSecondaryButton(
                        label: l10n.muffinNext,
                        icon: Icons.arrow_forward_rounded,
                        onTap: options.length < 2
                            ? null
                            : () => setState(() {
                                if (options.every(
                                  (c) => _seen.contains(c.id),
                                )) {
                                  _seen
                                    ..clear()
                                    ..add(item.id);
                                }
                                _selected = null;
                              }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 12),
        BauPanel(
          key: const ValueKey('muffin-quiz-card'),
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MuffinQuizScreen()),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  // On narrow screens the Agent button floats over this last
                  // card: keep the text clear of it and drop the chevron.
                  final compact = box.maxWidth < 520;
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Image.asset(
                          MuffinContentAssets.quiz,
                          width: 88,
                          height: 88,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.muffinChallenge,
                                style: BauDesign.title,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.muffinQuizSubtitle,
                                style: BauDesign.body.copyWith(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        if (compact)
                          const SizedBox(width: 64)
                        else
                          const BauChevron(),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.item});
  final MuffinContent item;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      onPressed: () async {
        try {
          await launchUrl(item.url, mode: LaunchMode.externalApplication);
        } catch (_) {
          // The educational content remains available offline.
        }
      },
      child: Text(
        '${l10n.muffinSource}: ${item.source}',
        style: const TextStyle(
          fontSize: 12,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
  );
}

/// Small notice on cards that still need a veterinarian's check.
class _VetNotice extends StatelessWidget {
  const _VetNotice();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 14,
          color: BauDesign.brown,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            l10n.muffinVetNotice,
            style: BauDesign.body.copyWith(
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Notice for archive content that no editor has checked yet.
class _UnverifiedNotice extends StatelessWidget {
  const _UnverifiedNotice();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 14,
          color: BauDesign.brown,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            l10n.muffinUnverifiedNotice,
            style: BauDesign.body.copyWith(
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    ),
  );
}

class MuffinQuizScreen extends StatefulWidget {
  const MuffinQuizScreen({super.key});

  @override
  State<MuffinQuizScreen> createState() => _MuffinQuizScreenState();
}

class _MuffinQuizScreenState extends State<MuffinQuizScreen> {
  Future<List<MuffinContent>> _catalog = MuffinContent.load();
  List<MuffinQuestion> _questions = [];
  int _index = 0;
  int _score = 0;
  bool? _selected;
  bool _complete = false;

  void _start(List<MuffinContent> catalog, int count) => setState(() {
    _questions = MuffinQuestion.session(catalog, count);
    _index = 0;
    _score = 0;
    _selected = null;
    _complete = false;
  });

  void _answer(bool answer) {
    if (_selected != null || _complete) return;
    setState(() {
      _selected = answer;
      if (answer == _questions[_index].answer) _score++;
    });
  }

  void _next() {
    if (_selected == null || _complete) return;
    setState(() {
      if (_index == _questions.length - 1) {
        _complete = true;
      } else {
        _index++;
        _selected = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    key: ValueKey((_questions.length, _index, _complete)),
    title: l10n.muffinQuiz,
    children: (width, scale) => [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SettingsHero(
            asset: MuffinContentAssets.quiz,
            size: 190 * scale,
            visibleBottom: .96,
            child: BauPanel(
              child: _complete
                  ? _result()
                  : _questions.isNotEmpty
                  ? _question()
                  : _choose(),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        l10n.muffinEducational,
        textAlign: TextAlign.center,
        style: BauDesign.body.copyWith(fontSize: 12),
      ),
    ],
  );

  Widget _choose() => FutureBuilder<List<MuffinContent>>(
    future: _catalog,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            Text(l10n.muffinUnavailable),
            BauPrimaryButton(
              label: l10n.muffinRetry,
              onTap: () => setState(() => _catalog = MuffinContent.load()),
            ),
          ],
        );
      }
      final catalog = snapshot.data;
      if (catalog == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final playable = catalog.where((c) => c.canQuiz).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.muffinQuizSubtitle,
            textAlign: TextAlign.center,
            style: BauDesign.title,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.muffinQuizChoose,
            textAlign: TextAlign.center,
            style: BauDesign.body,
          ),
          const SizedBox(height: 16),
          for (final count in [5, 10, 15, 20]) ...[
            BauPrimaryButton(
              key: ValueKey('muffin-count-$count'),
              label: l10n.muffinQuizCount(count),
              onTap: playable.length >= count
                  ? () => _start(playable, count)
                  : null,
              trailing: Icons.arrow_forward_rounded,
            ),
            const SizedBox(height: 9),
          ],
        ],
      );
    },
  );

  Widget _question() {
    final q = _questions[_index];
    final answered = _selected != null;
    final correct = _selected == q.answer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.muffinQuizProgress(_index + 1, _questions.length),
          textAlign: TextAlign.center,
          style: BauDesign.title.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (_index + (answered ? 1 : 0)) / _questions.length,
          color: BauDesign.action,
          backgroundColor: const Color(0xffd7eafa),
        ),
        const SizedBox(height: 20),
        Text(q.statement, textAlign: TextAlign.center, style: BauDesign.title),
        const SizedBox(height: 20),
        if (!answered) ...[
          BauPrimaryButton(
            key: const ValueKey('muffin-true'),
            label: l10n.muffinTrue,
            leading: Icons.check_circle_outline,
            onTap: () => _answer(true),
          ),
          const SizedBox(height: 10),
          BauSecondaryButton(
            key: const ValueKey('muffin-false'),
            label: l10n.muffinFalse,
            icon: Icons.cancel_outlined,
            onTap: () => _answer(false),
          ),
        ] else ...[
          BauPanel(
            color: correct ? const Color(0xffe7f6dc) : const Color(0xffffefd4),
            shadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  correct ? l10n.muffinCorrect : l10n.muffinIncorrect,
                  style: BauDesign.title.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.muffinAnswer(
                    q.answer ? l10n.muffinTrue : l10n.muffinFalse,
                  ),
                  style: BauDesign.body.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(q.explanation, style: BauDesign.body),
                if (q.content.vetReview) const _VetNotice(),
                _SourceLink(item: q.content),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BauPrimaryButton(
            key: const ValueKey('muffin-next-question'),
            label: _index == _questions.length - 1
                ? l10n.muffinShowResult
                : l10n.muffinNextQuestion,
            trailing: Icons.arrow_forward_rounded,
            onTap: _next,
          ),
        ],
      ],
    );
  }

  Widget _result() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(
        _score == _questions.length ? Icons.emoji_events_rounded : Icons.pets,
        color: const Color(0xffd99b12),
        size: 54,
      ),
      const SizedBox(height: 8),
      Text(
        l10n.muffinResultTitle,
        textAlign: TextAlign.center,
        style: BauDesign.title,
      ),
      const SizedBox(height: 12),
      Text(
        '$_score / ${_questions.length}',
        textAlign: TextAlign.center,
        style: BauDesign.title.copyWith(fontSize: 44, color: BauDesign.action),
      ),
      Text(
        l10n.muffinResultScore(_score, _questions.length),
        textAlign: TextAlign.center,
        style: BauDesign.body,
      ),
      const SizedBox(height: 16),
      Text(
        muffinResult(_score, _questions.length),
        textAlign: TextAlign.center,
        style: BauDesign.title.copyWith(fontSize: 19),
      ),
      const SizedBox(height: 18),
      BauPrimaryButton(
        label: l10n.muffinPlayAgain,
        leading: Icons.replay,
        onTap: () => setState(() {
          _questions = [];
          _complete = false;
        }),
      ),
      const SizedBox(height: 10),
      BauSecondaryButton(
        label: l10n.msgChiudi,
        onTap: () => Navigator.pop(context),
      ),
    ],
  );
}

class MuffinPreferencesScreen extends StatefulWidget {
  const MuffinPreferencesScreen({super.key});

  @override
  State<MuffinPreferencesScreen> createState() =>
      _MuffinPreferencesScreenState();
}

class _MuffinPreferencesScreenState extends State<MuffinPreferencesScreen> {
  late bool _enabled;
  late int _topics;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _enabled = store.muffinCuriositiesEnabled;
    _topics = store.muffinTopics;
  }

  bool get _valid =>
      !_enabled ||
      (_topics & (MuffinTopics.dogs | MuffinTopics.cats | MuffinTopics.both) !=
              0 &&
          _topics & (MuffinTopics.curiosities | MuffinTopics.myths) != 0);

  Future<void> _save() async {
    if (_saving || !_valid) return;
    setState(() => _saving = true);
    try {
      await context.read<AppStore>().setMuffinPreferences(_enabled, _topics);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSaveError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _option(int flag, String label) => CheckboxListTile(
    title: Text(label),
    value: _topics & flag != 0,
    onChanged: _saving || !_enabled
        ? null
        : (value) => setState(() {
            _topics = value == true ? _topics | flag : _topics & ~flag;
          }),
  );

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.muffinPreferences,
    children: (width, scale) => [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SettingsHero(
            asset: MuffinContentAssets.curiosita,
            size: 160 * scale,
            visibleBottom: .96,
            child: BauPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    title: Text(l10n.muffinHomeEnabled),
                    value: _enabled,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _enabled = value),
                  ),
                  const Divider(),
                  Text(l10n.muffinTopics, style: BauDesign.title),
                  _option(MuffinTopics.dogs, l10n.muffinDogs),
                  _option(MuffinTopics.cats, l10n.muffinCats),
                  _option(MuffinTopics.both, l10n.muffinBoth),
                  const Divider(),
                  Text(l10n.muffinContentTypes, style: BauDesign.title),
                  _option(MuffinTopics.curiosities, l10n.muffinFactsOnly),
                  _option(MuffinTopics.myths, l10n.muffinMythsOnly),
                  if (!_valid) Text(l10n.muffinNoTopics, style: BauDesign.body),
                  const SizedBox(height: 8),
                  BauPrimaryButton(
                    label: l10n.msgSalva,
                    busy: _saving,
                    onTap: _valid ? _save : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
