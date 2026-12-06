// Do you make it to the stop before the bus? Decided in seconds, said in
// the minutes the card shows.

import 'package:bondi_uy/contract/model.dart';
import 'package:bondi_uy/ui/trip/trip_panel.dart';
import 'package:flutter_test/flutter_test.dart';

BusInPath _bus(int minutes, {int? meters, bool live = true}) => BusInPath(
  line: '468',
  minutes: minutes,
  live: live,
  position: live ? const Coordinate(-34.9, -56.16) : null,
  metersUntilStop: meters,
);

void main() {
  test(
    'a live bus 60 m away beats 50 m of walking, though both read 1 min',
    () {
      // Seen in simulated mode: "Llegás justo: apurá el paso", and the bus
      // left. Before, the race was decided in whole minutes: 1 against 1.
      expect(raceOf(_bus(1, meters: 60), 36).$1, RaceResult.late);
    },
  );

  test('a far bus in traffic keeps its ETA', () {
    // 600 m at full speed is 72 s, but "in 5 min" says it is slow.
    expect(raceOf(_bus(5, meters: 600), 180), (RaceResult.spare, 2));
  });

  test('just in time, and without a live position', () {
    expect(raceOf(_bus(3, meters: 900), 150).$1, RaceResult.tight);
    expect(raceOf(_bus(2, live: false), 90).$1, RaceResult.tight);
    // By timetable, "Pasa en 2 min" is 2 min at most.
    expect(raceOf(_bus(2, live: false), 130).$1, RaceResult.late);
  });
}
