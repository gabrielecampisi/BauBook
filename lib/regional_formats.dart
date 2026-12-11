import 'package:intl/intl.dart';

import 'l10n.dart';

/// Units change the labels only; numeric records are never converted.
enum WeightUnit {
  kg('kg'),
  lb('lb');

  const WeightUnit(this.symbol);
  final String symbol;
}

enum DistanceUnit {
  km('km'),
  mi('mi');

  const DistanceUnit(this.symbol);
  final String symbol;
}

enum VolumeUnit {
  ml('mL'),
  usFlOz('US fl oz');

  const VolumeUnit(this.symbol);
  final String symbol;
}

class RegionalFormats {
  const RegionalFormats({
    this.weight = WeightUnit.kg,
    this.distance = DistanceUnit.km,
    this.volume = VolumeUnit.ml,
    this.currency = 'EUR',
  });
  final WeightUnit weight;
  final DistanceUnit distance;
  final VolumeUnit volume;
  final String currency;
  static RegionalFormats current = const RegionalFormats();
  static const currencies = [
    'EUR',
    'USD',
    'GBP',
    'CAD',
    'AUD',
    'CHF',
    'JPY',
    'CNY',
    'INR',
    'BRL',
    'MXN',
    'NZD',
    'SEK',
    'NOK',
    'DKK',
    'PLN',
    'CZK',
    'HUF',
    'RON',
    'BGN',
    'TRY',
    'RUB',
    'UAH',
    'ZAR',
    'KRW',
    'HKD',
    'SGD',
    'TWD',
    'THB',
    'IDR',
    'MYR',
    'PHP',
    'VND',
    'AED',
    'SAR',
    'ILS',
    'ARS',
    'CLP',
    'COP',
    'PEN',
    'UYU',
    'CRC',
    'EGP',
    'MAD',
    'NGN',
    'KES',
    'PKR',
    'BDT',
    'ISK',
    'KWD',
    'QAR',
    'OMR',
    'BHD',
    'JOD',
  ];
  static String validCurrency(Object? v) =>
      v is String && currencies.contains(v) ? v : 'EUR';
  factory RegionalFormats.fromJson(
    Map<dynamic, dynamic> json,
  ) => RegionalFormats(
    weight:
        WeightUnit.values.where((v) => v.name == json['weight']).firstOrNull ??
        WeightUnit.kg,
    distance:
        DistanceUnit.values
            .where((v) => v.name == json['distance'])
            .firstOrNull ??
        DistanceUnit.km,
    volume:
        VolumeUnit.values.where((v) => v.name == json['volume']).firstOrNull ??
        VolumeUnit.ml,
    currency: validCurrency(json['currency']),
  );
  Map<String, String> toJson() => {
    'weight': weight.name,
    'distance': distance.name,
    'volume': volume.name,
    'currency': currency,
  };
  String number(double v, {int decimals = 2}) => NumberFormat(
    '0${decimals == 0 ? '' : '.${'#' * decimals}'}',
    L10n.code,
  ).format(v);
  String weightText(double value, {int decimals = 2}) =>
      '${number(value, decimals: decimals)} ${weight.symbol}';
  String distanceText(double value) =>
      '${number(value, decimals: 1)} ${distance.symbol}';
  String get weightLabel => l10n.regionalWeightLabel(weight.symbol);
  String get dosageRateLabel => weight == WeightUnit.kg
      ? l10n.msgMgPerKg
      : l10n.regionalMgPerUnit(weight.symbol);
  String get concentrationLabel => volume == VolumeUnit.ml
      ? l10n.msgMgPerMl
      : l10n.regionalMgPerUnit(volume.symbol);
}

/// Currency codes are explicit except EUR, which keeps the familiar symbol.
String formatMoney(double amount, String currency) {
  final code = RegionalFormats.validCurrency(currency);
  final fmt = NumberFormat('#,##0.00', L10n.code);
  return '${code == 'EUR' ? '€' : code} ${fmt.format(amount).trim()}';
}

String formatTotals(Map<String, double> totals) => totals.isEmpty
    ? formatMoney(0, RegionalFormats.current.currency)
    : totals.entries.map((e) => formatMoney(e.value, e.key)).join(' · ');
