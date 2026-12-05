// Gunzip of the planner packs. The phone and the desktop have dart:io; the
// web build does not (there the on-device planner is not used).
export 'gunzip_io.dart' if (dart.library.js_interop) 'gunzip_web.dart';
