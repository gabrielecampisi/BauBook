import 'dart:math';

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/muffin_content.dart';
import 'package:baubook/muffin_content_assets.dart';
import 'package:baubook/screens/muffin_content_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MuffinContent> catalog;
  setUpAll(() async {
    catalog = await MuffinContent.load();
  });

  test('All five languages have distinct true and false variants', () {
    expect(catalog.length, greaterThanOrEqualTo(800));
    expect(catalog.where((c) => c.isMyth).length, greaterThanOrEqualTo(100));
    expect(catalog.map((c) => c.id).toSet().length, catalog.length);
    for (final item in catalog) {
      expect(item.url.scheme, 'https');
      expect(item.source, isNotEmpty);
      expect(item.translations.keys.toSet(), L10n.supported.toSet());
      for (final t in item.translations.values) {
        expect(t['fact'], isNotEmpty);
      }
      if (item.canQuiz) {
        for (final t in item.translations.values) {
          expect(t['true'], isNotEmpty);
          expect(t['false'], isNot(t['true']));
        }
      } else {
        expect(item.verified, isFalse);
      }
    }
    for (final count in [5, 10, 15, 20]) {
      for (var seed = 0; seed < 20; seed++) {
        final session = MuffinQuestion.session(
          catalog,
          count,
          random: Random(seed),
        );
        expect(session.length, count);
        expect(session.map((q) => q.content.id).toSet().length, count);
        expect(
          (session.where((q) => q.answer).length * 2 - count).abs(),
          lessThanOrEqualTo(1),
        );
      }
    }
  });

  test('Cards that need a vet carry a source and the localized notice', () {
    final flagged = catalog.where((c) => c.vetReview).toList();
    expect(flagged.length, greaterThanOrEqualTo(70));
    final unverified = catalog.where((c) => !c.verified).toList();
    expect(unverified.length, greaterThanOrEqualTo(700));
    expect(unverified.every((c) => c.vetReview), isTrue);
    expect(unverified.any((c) => c.canQuiz), isFalse);
    for (final item in flagged) {
      expect(item.source, isNotEmpty);
      expect(item.url.scheme, 'https');
    }
    for (final language in L10n.supported) {
      L10n.code = language;
      expect(l10n.muffinVetNotice, isNotEmpty);
      expect(l10n.muffinUnverifiedNotice, isNotEmpty);
    }
  });

  test('Filters distinguish species and content kinds', () {
    final dogs = catalog.where(
      (c) => MuffinTopics.includes(
        c,
        MuffinTopics.dogs | MuffinTopics.curiosities,
      ),
    );
    expect(dogs, isNotEmpty);
    expect(dogs.every((c) => !c.isMyth && c.category == 'cani'), isTrue);
    expect(catalog.where((c) => MuffinTopics.includes(c, 0)), isEmpty);
  });

  test('Localized result bands and choices', () {
    final original = L10n.code;
    addTearDown(() => L10n.code = original);
    for (final language in L10n.supported) {
      L10n.code = language;
      expect(muffinResult(20, 20), l10n.muffinResultPerfect);
      expect(muffinResult(16, 20), l10n.muffinResultGreat);
      expect(muffinResult(12, 20), l10n.muffinResultGood);
      expect(muffinResult(8, 20), l10n.muffinResultPractice);
      expect(muffinResult(0, 20), l10n.muffinResultBeginner);
      expect(l10n.muffinQuizCount(15), contains('15'));
      expect(l10n.muffinResultScore(3, 5), contains('3'));
    }
  });

  testWidgets(
    'Quiz chooses size and gives immediate feedback and final score',
    (t) async {
      final original = L10n.code;
      L10n.code = 'it';
      addTearDown(() => L10n.code = original);
      await t.pumpWidget(const MaterialApp(home: MuffinQuizScreen()));
      await t.pumpAndSettle();
      for (final count in [5, 10, 15, 20]) {
        expect(find.byKey(ValueKey('muffin-count-$count')), findsOneWidget);
      }
      final choose = find.byKey(const ValueKey('muffin-count-5'));
      await t.ensureVisible(choose);
      await t.pumpAndSettle();
      await t.tap(choose);
      await t.pumpAndSettle();
      for (int i = 0; i < 5; i++) {
        expect(find.text(l10n.muffinQuizProgress(i + 1, 5)), findsOneWidget);
        final answer = find.byKey(const ValueKey('muffin-true'));
        await t.ensureVisible(answer);
        await t.pumpAndSettle();
        await t.tap(answer);
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('muffin-true')), findsNothing);
        final next = find.byKey(const ValueKey('muffin-next-question'));
        await t.ensureVisible(next);
        await t.pumpAndSettle();
        await t.tap(next);
        await t.pumpAndSettle();
      }
      // Choosing true every time gets 2 or 3 of 5, by design.
      expect(find.text(l10n.muffinResultTitle), findsOneWidget);
      expect(
        find.text(l10n.muffinResultScore(2, 5)).evaluate().isNotEmpty ||
            find.text(l10n.muffinResultScore(3, 5)).evaluate().isNotEmpty,
        isTrue,
      );
      expect(t.takeException(), isNull);
    },
  );

  test('Sessions reject impossible sizes', () {
    expect(
      () => MuffinQuestion.session(catalog, 0, random: Random(1)),
      throwsArgumentError,
    );
    expect(
      () => MuffinQuestion.session(
        catalog,
        catalog.length + 1,
        random: Random(1),
      ),
      throwsArgumentError,
    );
  });

  test('Muffin preferences survive an app restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = AppStore();
    await first.load();
    await first.setMuffinPreferences(
      false,
      MuffinTopics.dogs | MuffinTopics.myths,
    );
    final second = AppStore();
    await second.load();
    expect(second.muffinCuriositiesEnabled, isFalse);
    expect(second.muffinTopics, MuffinTopics.dogs | MuffinTopics.myths);
  });

  testWidgets('Next shows a different fact and remembers it', (t) async {
    final original = L10n.code;
    L10n.code = 'it';
    addTearDown(() => L10n.code = original);
    final store = AppStore()
      ..muffinCuriositiesEnabled = true
      ..muffinTopics = MuffinTopics.all;
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: HomeMuffinContent()),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('muffin-curiosity-card')), findsOneWidget);
    final first = store.muffinLastContentId;
    expect(first, isNotNull);
    final next = find.widgetWithText(BauSecondaryButton, l10n.muffinNext);
    await t.ensureVisible(next);
    await t.pumpAndSettle();
    await t.tap(next);
    await t.pumpAndSettle();
    expect(store.muffinLastContentId, isNotNull);
    expect(store.muffinLastContentId, isNot(first));
    expect(t.takeException(), isNull);
  });

  testWidgets('Home can hide facts without hiding quiz; localized art', (
    t,
  ) async {
    final original = L10n.code;
    L10n.code = 'fr';
    addTearDown(() => L10n.code = original);
    final store = AppStore()..muffinCuriositiesEnabled = false;
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: Scaffold(body: HomeMuffinContent())),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('muffin-curiosity-card')), findsNothing);
    expect(find.byKey(const ValueKey('muffin-quiz-card')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == MuffinContentAssets.quiz,
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });
}
