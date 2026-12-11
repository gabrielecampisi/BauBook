import 'dart:async';
import 'dart:js_interop';

@JS('navigator.geolocation')
external _Geolocation? get _geo;

extension type _Geolocation(JSObject _) implements JSObject {
  external void getCurrentPosition(JSFunction success, JSFunction error);
}

extension type _Position(JSObject _) implements JSObject {
  external _Coords get coords;
}

extension type _Coords(JSObject _) implements JSObject {
  external double get latitude;
  external double get longitude;
}

Future<(double, double)> currentLocation() async {
  final result = Completer<(double, double)>();
  final geo = _geo;
  if (geo == null) throw StateError('Geolocation unavailable');
  geo.getCurrentPosition(
    ((_Position p) {
      if (!result.isCompleted) {
        result.complete((p.coords.latitude, p.coords.longitude));
      }
    }).toJS,
    ((JSObject error) {
      if (!result.isCompleted) {
        result.completeError(StateError('Location denied'));
      }
    }).toJS,
  );
  return result.future;
}
