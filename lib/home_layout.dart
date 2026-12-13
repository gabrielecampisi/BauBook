/// A device-independent, backup-safe ordering of Home sections.
enum HomeSection {
  animals,
  reminder,
  activities,
  expenses,
  journal,
  sitter,
  quick,
  curiosity,
  quiz,
  advancedExpenses,
  healthReport,
}

class HomeLayout {
  const HomeLayout({
    this.order = HomeSection.values,
    this.hidden = const {
      HomeSection.advancedExpenses,
      HomeSection.healthReport,
    },
  });
  final List<HomeSection> order;
  final Set<HomeSection> hidden;

  bool visible(HomeSection section) =>
      section == HomeSection.animals || !hidden.contains(section);

  Map<String, dynamic> toJson() => {
    'order': order.map((s) => s.name).toList(),
    'hidden': hidden
        .where((s) => s != HomeSection.animals)
        .map((s) => s.name)
        .toList(),
  };

  static HomeLayout fromJson(Object? raw) {
    if (raw is! Map) return const HomeLayout();
    final order = <HomeSection>[];
    final names = raw['order'];
    if (names is List) {
      for (final name in names) {
        final section = HomeSection.values
            .where((s) => s.name == name)
            .firstOrNull;
        if (section != null && !order.contains(section)) order.add(section);
      }
    }
    order.addAll(HomeSection.values.where((s) => !order.contains(s)));
    final hidden = <HomeSection>{};
    final rawHidden = raw['hidden'];
    if (rawHidden is List) {
      hidden.addAll(
        HomeSection.values.where(
          (s) => s != HomeSection.animals && rawHidden.contains(s.name),
        ),
      );
    } else {
      hidden.addAll(const HomeLayout().hidden);
    }
    return HomeLayout(
      order: List.unmodifiable(order),
      hidden: Set.unmodifiable(hidden),
    );
  }
}
