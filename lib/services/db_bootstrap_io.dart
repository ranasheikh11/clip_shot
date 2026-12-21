import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Desktop: use SQLite through FFI. Must run before any database call.
Future<void> initDatabaseFactory() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
