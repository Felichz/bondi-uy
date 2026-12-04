// BondiUY's own backend (backend/gateway, docs/backend.md): the only server
// the app talks to. It holds the Intendencia's credentials and its budget of
// 10 calls per minute, OTP and the address search; phones never see a key.
//
// `--dart-define=BACKEND_URL=https://api.bondiuy.medanolabs.com`

import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:http/http.dart' as http;

import '../../contract/model.dart';
import '../ports.dart';

const backendUrl = String.fromEnvironment('BACKEND_URL');

/// Buses coming to a stop (`GET /v1/arrivals?stop=`).
class BackendArrivals implements ArrivalSource {
  final String base;
  final http.Client _http;

  BackendArrivals(this.base, {http.Client? client})
    : _http = client ?? http.Client();

  @override
  Future<List<StopArrival>> arrivals(String idStop) async {
    final http.Response resp;
    try {
      resp = await _http
          .get(Uri.parse('$base/v1/arrivals?stop=${Uri.encodeComponent(idStop)}'))
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      throw ServiceError('backend-arrivals', e);
    }
    // A stop the backend does not know has no buses (not an error).
    if (resp.statusCode == 404) return const [];
    if (resp.statusCode != 200) {
      throw ServiceError('backend-arrivals', 'HTTP ${resp.statusCode}');
    }
    return parseBackendArrivals(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }
}

/// Parses `{arrivals: [{bus, line, dest, min, lat, lng}], stale}`. Minutes
/// are the backend's estimate; the tracker refines them over the line's shape.
/// With `stale` (the Intendencia did not answer for a while) the buses are
/// shown as not live.
List<StopArrival> parseBackendArrivals(Map<String, dynamic> json) {
  final stale = json['stale'] == true;
  return [
    for (final e in (json['arrivals'] as List?) ?? const [])
      if (e is Map<String, dynamic>)
        if (_arrival(e, live: !stale) case final a?) a,
  ];
}

StopArrival? _arrival(Map<String, dynamic> e, {required bool live}) {
  final line = e['line']?.toString().trim();
  final min = e['min'];
  if (line == null || line.isEmpty || min is! num) return null;
  final lat = e['lat'], lng = e['lng'];
  return StopArrival(
    BusArrival(
      line: line,
      destination: e['dest']?.toString(),
      minutes: min < 0 ? 0 : min.round(),
      live: live,
      position:
          lat is num && lng is num
              ? Coordinate(lat.toDouble(), lng.toDouble())
              : null,
    ),
    vehicle: e['bus']?.toString(),
  );
}

/// Wakes OTP up (Cloud Run starts it when nobody used it for a while), so the
/// first plan does not wait. Nobody waits for the answer.
void warmBackend(String base, {http.Client? client}) {
  final c = client ?? http.Client();
  unawaited(
    c
        .get(Uri.parse('$base/v1/warm'))
        .timeout(const Duration(seconds: 5))
        .then((_) {}, onError: (_) {}),
  );
}

/// Does not ask for arrivals while the app is in the background: nobody looks
/// at them, and each one is a request to the backend. The callers keep the
/// last value they had (as with a network error).
class ForegroundArrivals implements ArrivalSource {
  final ArrivalSource inner;
  final bool Function() foreground;

  const ForegroundArrivals(this.inner, this.foreground);

  @override
  Future<List<StopArrival>> arrivals(String idStop) {
    if (!foreground()) {
      return Future.error(const ServiceError('arrivals', 'app in background'));
    }
    return inner.arrivals(idStop);
  }
}

/// Follows the app's lifecycle: whether it is on screen, and when it comes
/// back after being hidden (the moment to wake OTP up).
class OnScreen {
  bool visible = true;
  bool _wasHidden = false;

  /// Takes a new state; true when the app came back after being hidden.
  /// (Coming back goes through `inactive` before `resumed`.)
  bool change(AppLifecycleState s) {
    final resumed = s == AppLifecycleState.resumed;
    final cameBack = resumed && _wasHidden;
    if (resumed) _wasHidden = false;
    if (s == AppLifecycleState.hidden || s == AppLifecycleState.paused) {
      _wasHidden = true;
    }
    visible = resumed || s == AppLifecycleState.inactive;
    return cameBack;
  }
}
