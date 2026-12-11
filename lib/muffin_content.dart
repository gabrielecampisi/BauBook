import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import 'l10n.dart';

/// Offline educational material: reviewed cards plus archive facts marked
/// unverified. Unverified cards stay out of the quiz.
class MuffinContent {
  const MuffinContent({
    required this.id,
    required this.isMyth,
    required this.category,
    required this.source,
    required this.url,
    required this.translations,
    this.vetReview = false,
    this.verified = true,
  });

  factory MuffinContent.fromJson(Map<String, dynamic> json) => MuffinContent(
    id: json['id'] as String,
    isMyth: json['kind'] == 'myth',
    category: json['category'] as String,
    source: json['source'] as String,
    url: Uri.parse(json['url'] as String),
    vetReview: json['veterinary_review_required'] == true,
    verified: json['verified'] != false,
    translations: (json['translations'] as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, Map<String, String>.from(value as Map)),
    ),
  );

  final String id;
  final bool isMyth;
  final String category;
  final String source;
  final Uri url;

  /// True when the card needs a veterinarian check before being trusted.
  final bool vetReview;

  /// False for archive content that still needs an editorial review.
  final bool verified;
  final Map<String, Map<String, String>> translations;

  /// Only reviewed cards with a natural true/false pair enter the quiz.
  bool get canQuiz =>
      verified &&
      translations.values.every(
        (t) =>
            (t['true']?.isNotEmpty ?? false) &&
            (t['false']?.isNotEmpty ?? false),
      );

  String text(String field) =>
      (translations[L10n.code] ?? translations['en']!)[field]!;

  static List<MuffinContent>? _memoryCache;

  /// Offline catalog, decoded once per process. Home, preferences and quiz
  /// share the same immutable list, so later calls never wait on asset I/O.
  static Future<List<MuffinContent>> load() async {
    final cached = _memoryCache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/muffin_contenuti.json');
    final catalog = (jsonDecode(raw) as List)
        .map((e) => MuffinContent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(growable: false);
    _memoryCache = catalog;
    return catalog;
  }

  /// Test-only hook to force a fresh asset read.
  static void clearMemoryCache() => _memoryCache = null;
}

/// Flags for the Home information card only, not for quiz availability.
abstract final class MuffinTopics {
  static const dogs = 1;
  static const cats = 2;
  static const both = 4;
  static const curiosities = 8;
  static const myths = 16;
  static const all = dogs | cats | both | curiosities | myths;

  static bool includes(MuffinContent item, int mask) {
    final species = switch (item.category) {
      'cani' => dogs,
      'gatti' => cats,
      _ => both,
    };
    final kind = item.isMyth ? myths : curiosities;
    return mask & species != 0 && mask & kind != 0;
  }
}

class MuffinQuestion {
  const MuffinQuestion(this.content, this.answer);

  final MuffinContent content;
  final bool answer;

  String get statement => content.text(answer ? 'true' : 'false');
  String get explanation => content.text('fact');

  /// One question per concept. True/false variants are balanced and shuffled.
  static List<MuffinQuestion> session(
    List<MuffinContent> catalog,
    int count, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final unique = {
      for (final item in catalog.where((item) => item.canQuiz)) item.id: item,
    }.values.toList();
    if (count <= 0 || count > unique.length) {
      throw ArgumentError.value(count, 'count');
    }
    unique.shuffle(rng);
    final first = rng.nextBool();
    final answers = [for (var i = 0; i < count; i++) i.isEven ? first : !first]
      ..shuffle(rng);
    return [
      for (var i = 0; i < count; i++) MuffinQuestion(unique[i], answers[i]),
    ];
  }
}

String muffinResult(int score, int total) {
  final ratio = score / total;
  if (score == total) return l10n.muffinResultPerfect;
  if (ratio >= .8) return l10n.muffinResultGreat;
  if (ratio >= .6) return l10n.muffinResultGood;
  if (ratio >= .4) return l10n.muffinResultPractice;
  return l10n.muffinResultBeginner;
}
