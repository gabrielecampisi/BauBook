import 'package:flutter_test/flutter_test.dart';

import 'package:baubook/home_layout.dart';

void main() {
  test('default Plus includes diary and sitter, but not extra reports', () {
    const layout = HomeLayout();
    expect(layout.visible(HomeSection.animals), isTrue);
    expect(layout.visible(HomeSection.journal), isTrue);
    expect(layout.visible(HomeSection.sitter), isTrue);
    expect(layout.visible(HomeSection.advancedExpenses), isFalse);
  });

  test('restores order and visibility, cannot hide pets', () {
    final layout = HomeLayout.fromJson({
      'order': [
        'journal',
        'animals',
        'journal',
        'unknown',
        'summary',
        'backup',
      ],
      'hidden': ['animals', 'quiz', 'backup'],
    });
    expect(layout.order.take(3), [
      HomeSection.journal,
      HomeSection.animals,
      HomeSection.reminder,
    ]);
    expect(layout.order.toSet(), HomeSection.values.toSet());
    expect(
      layout.order.any((s) => s.name == 'summary' || s.name == 'backup'),
      isFalse,
    );
    expect(layout.visible(HomeSection.animals), isTrue);
    expect(layout.visible(HomeSection.quiz), isFalse);
    final restored = HomeLayout.fromJson(layout.toJson());
    expect(restored.order, layout.order);
    expect(restored.hidden, layout.hidden);
  });
}
