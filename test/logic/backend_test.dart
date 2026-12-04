// The app's side of the backend (lib/logic/services/backend.dart and the
// backend modes of the OTP planner and the address search).

import 'dart:convert';
import 'dart:io';

import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/backend.dart';
import 'package:bondi_uy/logic/services/otp.dart';
import 'package:bondi_uy/logic/services/places.dart';
import 'package:bondi_uy/contract/model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('the backend sends OTP the same query the app reads', () {
    // The backend holds the query (phones only send variables): if the app
    // asks for a new field, the backend must ask OTP for it too.
    final js = File('backend/gateway/src/index.js').readAsStringSync();
    final backend = RegExp(r'const PLAN_QUERY = `([\s\S]*?)`;').firstMatch(js)!;
    String norm(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
    expect(norm(backend.group(1)!), norm(queryPlanOtp));
  });

  test('arrivals: buses with their position, not live when stale', () {
    final json = {
      'at': 1796392453,
      'stale': false,
      'arrivals': [
        {'bus': '50:248', 'line': '60', 'dest': 'PORTONES', 'min': 3, 'lat': -34.9031, 'lng': -56.1563},
        {'bus': 'x', 'line': '', 'min': 2},
        {'bus': 'y', 'line': '141', 'min': 'soon'},
      ],
    };
    final l = parseBackendArrivals(json);
    expect(l, hasLength(1));
    expect(l.single.vehicle, '50:248');
    expect(l.single.data.line, '60');
    expect(l.single.data.destination, 'PORTONES');
    expect(l.single.data.minutes, 3);
    expect(l.single.data.live, isTrue);
    expect(l.single.data.position, const Coordinate(-34.9031, -56.1563));

    final stale = parseBackendArrivals({...json, 'stale': true});
    expect(stale.single.data.live, isFalse);
  });

  test('arrivals: an unknown stop has no buses; a failure is a ServiceError', () async {
    final notFound = BackendArrivals(
      'https://api.test',
      client: MockClient((_) async => http.Response('{"error":"stop"}', 404)),
    );
    expect(await notFound.arrivals('nope'), isEmpty);

    final down = BackendArrivals(
      'https://api.test',
      client: MockClient((_) async => http.Response('', 502)),
    );
    expect(down.arrivals('2971'), throwsA(isA<ServiceError>()));
  });

  test('the planner through the backend sends only the variables', () async {
    late Map<String, dynamic> sent;
    late Uri to;
    final planner = PlannerOtp.backend(
      'https://api.test',
      client: MockClient((r) async {
        to = r.url;
        sent = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response('{"data":{"plan":{"itineraries":[]}}}', 200);
      }),
    );
    final trips = await planner.plan(
      origin: const Coordinate(-34.889, -56.098),
      destination: const Coordinate(-34.906, -56.205),
      exit: DateTime.utc(2026, 12, 4, 17),
    );
    expect(trips, isEmpty);
    expect(to.toString(), 'https://api.test/v1/plan');
    expect(sent.containsKey('query'), isFalse);
    expect(sent['variables'], {
      'fromLat': -34.889,
      'fromLon': -56.098,
      'toLat': -34.906,
      'toLon': -56.205,
      'date': '2026-12-04',
      'time': '14:00:00',
      'n': 8,
    });
  });

  test('the address search through the backend reads Photon\'s answer', () async {
    late Uri asked;
    final places = PhotonPlaces.backend(
      'https://api.test',
      client: MockClient((r) async {
        asked = r.url;
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {'coordinates': [-56.18, -34.905]},
                'properties': {'osm_type': 'N', 'osm_id': 1, 'name': 'Palacio Salvo', 'city': 'Montevideo'},
              },
            ],
          }),
          200,
        );
      }),
    );
    final l = await places.suggestions('salvo');
    expect(asked.path, '/v1/places');
    expect(asked.queryParameters['q'], 'salvo');
    expect(l.single.name, 'Palacio Salvo');
  });

  test('no arrivals are asked for while the app is in the background', () async {
    var asked = 0;
    var visible = true;
    final source = ForegroundArrivals(
      BackendArrivals(
        'https://api.test',
        client: MockClient((_) async {
          asked++;
          return http.Response('{"arrivals":[]}', 200);
        }),
      ),
      () => visible,
    );
    await source.arrivals('2971');
    visible = false;
    await expectLater(source.arrivals('2971'), throwsA(isA<ServiceError>()));
    expect(asked, 1);
  });

  test('coming back after being hidden is noticed (it goes through inactive)', () {
    final screen = OnScreen();
    // A notification shade: inactive and back, never hidden.
    expect(screen.change(AppLifecycleState.inactive), isFalse);
    expect(screen.visible, isTrue);
    expect(screen.change(AppLifecycleState.resumed), isFalse);
    // Home button: inactive, hidden, paused... then back.
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      expect(screen.change(s), isFalse);
    }
    expect(screen.visible, isFalse);
    expect(screen.change(AppLifecycleState.hidden), isFalse);
    expect(screen.change(AppLifecycleState.inactive), isFalse);
    expect(screen.change(AppLifecycleState.resumed), isTrue);
    expect(screen.visible, isTrue);
  });
}
