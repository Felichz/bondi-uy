// Which app the person is using: the real one (GPS, live buses, Montevideo
// only) or the demo (recorded trips, works from anywhere).
//
// Only the real build lets the person choose (the Play Store app: most of its
// testers do not live in Montevideo); the web and the demo builds are the demo
// and nothing else. The composition root overrides [editionChoosableProvider]
// and gives [editionProvider] the choice saved last time.

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum Edition { demo, real }

/// Whether this build lets the person choose the edition.
final editionChoosableProvider = Provider<bool>((_) => false);

/// The edition chosen; null while the person has not chosen yet (only in a
/// build that lets them choose: the app asks before anything else).
final editionProvider = StateProvider<Edition?>((_) => null);
