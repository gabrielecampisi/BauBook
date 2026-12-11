import 'package:flutter/services.dart';

Future<(double, double)> currentLocation() async {
  final result = await const MethodChannel('it.baubook.app/location')
      .invokeListMethod<num>('current');
  if (result == null || result.length != 2) {
    throw PlatformException(code: 'location_unavailable');
  }
  return (result[0].toDouble(), result[1].toDouble());
}
