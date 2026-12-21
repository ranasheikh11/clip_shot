// dart:ffi (sqflite_common_ffi) only exists off the web.
export 'db_bootstrap_stub.dart' if (dart.library.ffi) 'db_bootstrap_io.dart';
