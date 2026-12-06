// The app's side of the backend (lib/logic/services/backend.dart and the
// backend mode of the address search).

import 'dart:convert';

import 'package:bondi_uy/logic/ports.dart';
import 'package:bondi_uy/logic/services/backend.dart';
import 'package:bondi_uy/logic/services/places.dart';
import 'package:bondi_uy/contract/model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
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

  test('the app is on screen unless it is hidden or paused', () {
    final screen = OnScreen();
    // A notification shade: inactive and back, never hidden.
    screen.change(AppLifecycleState.inactive);
    expect(screen.visible, isTrue);
    // Home button: inactive, hidden, paused... then back.
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      screen.change(s);
    }
    expect(screen.visible, isFalse);
    screen.change(AppLifecycleState.inactive);
    screen.change(AppLifecycleState.resumed);
    expect(screen.visible, isTrue);
  });
}
