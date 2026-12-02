// Map cartographic style in light and dark.
//
// The base map is sober (warm greys / graphite) and stays in the background;
// the only saturated thing is the trip: walking, bus and live bus.

import 'dart:ui';

import '../theme/sky.dart';

class MapStyle {
  final Brightness brightness;

  // --- base ---
  final Color land;
  final Color block;
  final Color commercial;
  final Color education;
  final Color grass;
  final Color forest;
  final Color arena;
  final Color water;
  final Color building;
  final Color street;
  final Color streetBorder;
  final Color avenue;
  final Color avenueBorder;
  final Color motorway;
  final Color motorwayBorder;
  final Color footway;
  final Color via;
  final Color label;
  final Color labelHalo;
  final Color neighborhood;

  // --- trip ---
  final Color walk;
  final Color walkFaint;
  final Color bus;
  final Color busFaint;
  final Color live;
  final Color scheduled;

  /// "Careful" (a long walk): the only amber on the map.
  final Color caution;
  final Color border; // outline of routes and markers
  final Color markerBackground;
  final Color ink;
  final Color networkStop;

  const MapStyle({
    required this.brightness,
    required this.land,
    required this.block,
    required this.commercial,
    required this.education,
    required this.grass,
    required this.forest,
    required this.arena,
    required this.water,
    required this.building,
    required this.street,
    required this.streetBorder,
    required this.avenue,
    required this.avenueBorder,
    required this.motorway,
    required this.motorwayBorder,
    required this.footway,
    required this.via,
    required this.label,
    required this.labelHalo,
    required this.neighborhood,
    required this.walk,
    required this.walkFaint,
    required this.bus,
    required this.busFaint,
    required this.live,
    required this.scheduled,
    required this.caution,
    required this.border,
    required this.markerBackground,
    required this.ink,
    required this.networkStop,
  });

  static const light = MapStyle(
    brightness: Brightness.light,
    land: Color(0xFFF4F3EF),
    block: Color(0xFFEFEEE9),
    commercial: Color(0xFFF1EDEA),
    education: Color(0xFFF2EEE3),
    grass: Color(0xFFDDEBD3),
    forest: Color(0xFFD1E4C6),
    arena: Color(0xFFF2EAD5),
    water: Color(0xFFC9DFF0),
    building: Color(0xFFE6E3DC),
    street: Color(0xFFFFFFFF),
    streetBorder: Color(0xFFE1DED6),
    avenue: Color(0xFFFFFFFF),
    avenueBorder: Color(0xFFD6D2C8),
    motorway: Color(0xFFFCEFD2),
    motorwayBorder: Color(0xFFE7D2A6),
    footway: Color(0xFFD5D1C7),
    via: Color(0xFFC4C1BA),
    label: Color(0xFF6A6E76),
    labelHalo: Color(0xFFF7F6F3),
    neighborhood: Color(0xFF8C9098),
    walk: Color(0xFF2563EB),
    walkFaint: Color(0xFF9DB7F3),
    bus: Color(0xFFE0412F),
    busFaint: Color(0xFFF0A79D),
    live: Color(0xFF0E9F6B),
    scheduled: Color(0xFF6B7C93),
    caution: Color(0xFFA55A00),
    border: Color(0xFFFFFFFF),
    markerBackground: Color(0xFFFFFFFF),
    ink: Color(0xFF111318),
    networkStop: Color(0xFF3B4250),
  );

  static const dark = MapStyle(
    brightness: Brightness.dark,
    land: Color(0xFF181B21),
    block: Color(0xFF1C2027),
    commercial: Color(0xFF1E2128),
    education: Color(0xFF1F2229),
    grass: Color(0xFF1B2721),
    forest: Color(0xFF192A21),
    arena: Color(0xFF26241F),
    water: Color(0xFF0E2233),
    building: Color(0xFF232830),
    street: Color(0xFF2A303A),
    streetBorder: Color(0xFF15181D),
    avenue: Color(0xFF363D49),
    avenueBorder: Color(0xFF14171C),
    motorway: Color(0xFF4A4436),
    motorwayBorder: Color(0xFF15171B),
    footway: Color(0xFF30353E),
    via: Color(0xFF3A3F48),
    label: Color(0xFF9CA4B2),
    labelHalo: Color(0xFF181B21),
    neighborhood: Color(0xFF79818E),
    walk: Color(0xFF6B9BFF),
    walkFaint: Color(0xFF34466E),
    bus: Color(0xFFFF6A55),
    busFaint: Color(0xFF6B3A35),
    live: Color(0xFF36D08F),
    scheduled: Color(0xFFA3B0C2),
    caution: Color(0xFFF2A93B),
    border: Color(0xFF0E1014),
    markerBackground: Color(0xFF22262E),
    ink: Color(0xFFF2F4F7),
    networkStop: Color(0xFFB9C1CE),
  );

  /// Boleto: a printed street plan on the same cream paper as the ticket.
  /// Sepia blocks, olive parks, a faded teal sea; the trip in ink (navy for
  /// walking, red for the bus).
  static const boletoLight = MapStyle(
    brightness: Brightness.light,
    land: Color(0xFFF1E9D6),
    block: Color(0xFFEBE2CC),
    commercial: Color(0xFFECDFC8),
    education: Color(0xFFEDE2C6),
    grass: Color(0xFFD9DFBC),
    forest: Color(0xFFCCD5AC),
    arena: Color(0xFFF0DFB5),
    water: Color(0xFFBFD5D0),
    building: Color(0xFFE2D7BE),
    street: Color(0xFFFBF6EA),
    streetBorder: Color(0xFFD6C8A9),
    avenue: Color(0xFFFFFBF2),
    avenueBorder: Color(0xFFC2B08A),
    motorway: Color(0xFFF2D59C),
    motorwayBorder: Color(0xFFCBA765),
    footway: Color(0xFFD0C2A1),
    via: Color(0xFFB2A385),
    label: Color(0xFF3F4657),
    labelHalo: Color(0xFFF3ECDB),
    neighborhood: Color(0xFF75694F),
    walk: Color(0xFF24489A),
    walkFaint: Color(0xFFA4B2D3),
    bus: Color(0xFFC8372D),
    busFaint: Color(0xFFE2A79B),
    live: Color(0xFF2D7A4B),
    scheduled: Color(0xFF6A6876),
    caution: Color(0xFF9A5A12),
    border: Color(0xFFFBF6EA),
    markerBackground: Color(0xFFFBF6EA),
    ink: Color(0xFF1F2533),
    networkStop: Color(0xFF4A4856),
  );

  /// Boleto at night: navy paper, cream ink, like a timetable under a
  /// street lamp.
  static const boletoDark = MapStyle(
    brightness: Brightness.dark,
    land: Color(0xFF171C29),
    block: Color(0xFF1B2130),
    commercial: Color(0xFF1D2231),
    education: Color(0xFF1E2332),
    grass: Color(0xFF1C2622),
    forest: Color(0xFF1A2720),
    arena: Color(0xFF292619),
    water: Color(0xFF0F2130),
    building: Color(0xFF222838),
    street: Color(0xFF2B3244),
    streetBorder: Color(0xFF12151F),
    avenue: Color(0xFF39405A),
    avenueBorder: Color(0xFF10131C),
    motorway: Color(0xFF4D4430),
    motorwayBorder: Color(0xFF12141B),
    footway: Color(0xFF2F3548),
    via: Color(0xFF3C4259),
    label: Color(0xFFCFC5AE),
    labelHalo: Color(0xFF171C29),
    neighborhood: Color(0xFFA59A80),
    walk: Color(0xFF93AAE6),
    walkFaint: Color(0xFF39476F),
    bus: Color(0xFFF07459),
    busFaint: Color(0xFF6E3A33),
    live: Color(0xFF63C48D),
    scheduled: Color(0xFFAFA99A),
    caution: Color(0xFFE6A84A),
    border: Color(0xFF0E1119),
    markerBackground: Color(0xFF232A3B),
    ink: Color(0xFFEDE4CF),
    networkStop: Color(0xFFC4BBA6),
  );

  static MapStyle of(Brightness b) => b == Brightness.dark ? dark : light;

  /// This map under [k]'s light: land, blocks and buildings lean to the
  /// sky's land color, the water to its water, the trip takes its colors.
  /// Streets and labels stay as they are, so the map still reads.
  MapStyle under(Sky k) {
    Color to(Color c, Color target, double t) => Color.lerp(c, target, t)!;
    final l = k.land;
    return MapStyle(
      brightness: brightness,
      land: to(land, l, 0.75),
      block: to(block, l, 0.6),
      commercial: to(commercial, l, 0.6),
      education: to(education, l, 0.6),
      // At night the parks go to the sky's indigo, not to mud.
      grass: to(grass, l, brightness == Brightness.dark ? 0.55 : 0.25),
      forest: to(forest, l, brightness == Brightness.dark ? 0.55 : 0.25),
      arena: to(arena, l, 0.3),
      water: to(water, k.water, 0.8),
      building: to(building, l, 0.45),
      street: brightness == Brightness.dark ? to(street, l, 0.3) : street,
      streetBorder: to(streetBorder, l, 0.35),
      avenue: brightness == Brightness.dark ? to(avenue, l, 0.25) : avenue,
      avenueBorder: to(avenueBorder, l, 0.3),
      motorway: motorway,
      motorwayBorder: motorwayBorder,
      footway: to(footway, l, 0.3),
      via: via,
      label: to(label, k.ink, 0.35),
      labelHalo: to(labelHalo, l, 0.75),
      neighborhood: to(neighborhood, k.soft, 0.5),
      walk: k.walk,
      walkFaint: to(k.walk, l, 0.55),
      bus: k.bus,
      busFaint: to(k.bus, l, 0.55),
      live: k.live,
      scheduled: to(k.soft, k.ink, 0.15),
      caution: k.alert ?? caution,
      border: brightness == Brightness.dark ? to(border, l, 0.4) : border,
      markerBackground: to(markerBackground, l, 0.3),
      ink: k.ink,
      networkStop: to(networkStop, k.ink, 0.4),
    );
  }
}
