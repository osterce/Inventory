import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Simple Drift database opener. Real tables/DAOs will be added later.
Future<DatabaseConnection> openConnection() async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(p.join(dir.path, 'inventory.sqlite'));
  return DatabaseConnection(NativeDatabase(file));
}
