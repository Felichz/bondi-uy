import 'dart:io' show GZipCodec;
import 'dart:typed_data';

Uint8List gunzipBytes(Uint8List gz) =>
    Uint8List.fromList(GZipCodec().decode(gz));
