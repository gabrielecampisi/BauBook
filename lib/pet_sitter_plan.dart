/// User-authored care instructions and explicit export preferences.
class PetSitterPlan {
  const PetSitterPlan({
    this.feeding = '',
    this.routine = '',
    this.care = '',
    this.emergency = '',
    this.includeOwner = false,
    this.includeVet = false,
    this.includeHealth = false,
    this.includeTherapies = false,
  });

  final String feeding, routine, care, emergency;
  final bool includeOwner, includeVet, includeHealth, includeTherapies;
  static const maxLength = 2000;

  bool get isValid => [
    feeding,
    routine,
    care,
    emergency,
  ].every((value) => value.length <= maxLength);
  bool get isEmpty =>
      [feeding, routine, care, emergency].every((value) => value.isEmpty) &&
      !includeOwner &&
      !includeVet &&
      !includeHealth &&
      !includeTherapies;

  Map<String, dynamic> toJson() => {
    'feeding': feeding,
    'routine': routine,
    'care': care,
    'emergency': emergency,
    'includeOwner': includeOwner,
    'includeVet': includeVet,
    'includeHealth': includeHealth,
    'includeTherapies': includeTherapies,
  };

  static PetSitterPlan? fromJson(Object? raw) {
    if (raw is! Map) return null;
    const texts = ['feeding', 'routine', 'care', 'emergency'];
    const flags = [
      'includeOwner',
      'includeVet',
      'includeHealth',
      'includeTherapies',
    ];
    if (texts.any((k) => raw.containsKey(k) && raw[k] is! String) ||
        flags.any((k) => raw.containsKey(k) && raw[k] is! bool)) {
      return null;
    }
    final plan = PetSitterPlan(
      feeding: (raw['feeding'] as String?) ?? '',
      routine: (raw['routine'] as String?) ?? '',
      care: (raw['care'] as String?) ?? '',
      emergency: (raw['emergency'] as String?) ?? '',
      includeOwner: raw['includeOwner'] == true,
      includeVet: raw['includeVet'] == true,
      includeHealth: raw['includeHealth'] == true,
      includeTherapies: raw['includeTherapies'] == true,
    );
    return plan.isValid ? plan : null;
  }
}
