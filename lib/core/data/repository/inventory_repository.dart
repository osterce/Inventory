import '../datasources/inventory_local_data_source.dart';
import '../datasources/inventory_remote_data_source.dart';
import '../sync/sync_service.dart';
import 'package:dartz/dartz.dart';
import '../../error/failure.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import '../local/app_database.dart' show InventoryData;

abstract class InventoryRepository {
  Future<void> init();
  Future<Either<Failure, bool>> createInventory(InventoryData i);
  Future<Either<Failure, List<InventoryData>>> getAllInventory();
  Future<Either<Failure, bool>> updateInventory(InventoryData i);
  Future<Either<Failure, bool>> deleteInventory(String id);
}

class InventoryRepositoryImpl implements InventoryRepository {
  final InventoryLocalDataSource local;
  final InventoryRemoteDataSource remote;
  final SyncService? syncService;
  final Connectivity? connectivity;

  InventoryRepositoryImpl({required this.local, required this.remote, this.syncService, this.connectivity});

  @override
  Future<void> init() async {
    await local.init();
    await remote.init();
    // Normalize updated_at values in inventory using the public local API.
    // We avoid calling into the underlying `db` directly so this code works
    // against the InventoryLocalDataSource interface. For any row where we
    // can't parse the timestamp, we set `updated_at = NULL` (idempotent).
    try {
      final rows = await local.getAllInventoryRaw();
      DateTime? tryParse(dynamic rawVal) {
        try {
          if (rawVal == null) return null;
          if (rawVal is DateTime) return rawVal.toUtc();
          final s = rawVal.toString().trim();
          if (s.isEmpty) return null;
          // If it's a pure integer string, try interpret as epoch seconds or ms
          if (RegExp(r'^\d+$').hasMatch(s)) {
            final asInt = int.tryParse(s);
            if (asInt != null) {
              // Heuristic: if > 1e12 assume milliseconds
              if (asInt > 1000000000000) return DateTime.fromMillisecondsSinceEpoch(asInt, isUtc: true);
              return DateTime.fromMillisecondsSinceEpoch(asInt * 1000, isUtc: true);
            }
          }
          // Replace common space between date and time with 'T' to help parsing
          String norm = s.replaceFirst(' ', 'T');
          final dt = DateTime.tryParse(norm);
          if (dt != null) return dt.toUtc();
          final cleaned = norm.replaceAll(RegExp(r"[^0-9T:\-+.Z]"), '');
          return DateTime.tryParse(cleaned)?.toUtc();
        } catch (_) {
          return null;
        }
      }

      for (final row in rows) {
        try {
          final id = row['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          final productId = row['product_id']?.toString() ?? '';
          final warehouseId = row['warehouse_id']?.toString() ?? '';
          final qtyRaw = row['quantity'];
          final int qty = qtyRaw is int ? qtyRaw : int.tryParse(qtyRaw?.toString() ?? '') ?? 0;
          final parsed = tryParse(row['updated_at']);

          // Build InventoryData and upsert via the local datasource so we
          // don't rely on a direct DB handle. This will either normalize the
          // updated_at to a proper DateTime or set it to null when unparsable.
          final inventory = InventoryData(id: id, productId: productId, warehouseId: warehouseId, quantity: qty, updatedAt: parsed);
          try {
            await local.insertOrUpdateInventory(inventory);
            if (parsed == null) {
              developer.log('inventory_repository: normalized updated_at -> NULL for id=$id', name: 'inventory_repository');
            } else {
              developer.log('inventory_repository: normalized updated_at -> ${parsed.toIso8601String()} for id=$id', name: 'inventory_repository');
            }
          } catch (e) {
            developer.log('inventory_repository: failed upserting normalized inventory id=$id err=$e', name: 'inventory_repository', error: e);
          }
        } catch (e, st) {
          developer.log('inventory_repository: normalize row failed err=$e', name: 'inventory_repository', error: e, stackTrace: st);
        }
      }
    } catch (e, st) {
      developer.log('inventory_repository: normalize migration failed err=$e', name: 'inventory_repository', error: e, stackTrace: st);
    }

    // Cleanup orphan inventory rows (created by previous buggy flows that inserted empty rows)
    try {
      // Use a raw fetch to avoid Drift mapping errors if some rows have
      // malformed types (e.g. timestamp in product_id). We'll inspect the
      // raw maps and only operate when types/values are sane.
      final allRaw = await local.getAllInventoryRaw();
      for (final row in allRaw) {
        try {
          final id = row['id']?.toString() ?? '';
          final pid = row['product_id'];
          final wid = row['warehouse_id'];
          // If pid/wid are strings, check emptiness; otherwise log and skip.
          if (pid is String && wid is String) {
            if (pid.trim().isEmpty || wid.trim().isEmpty) {
              try {
                if (id.isNotEmpty) {
                  await local.deleteInventory(id);
                  developer.log('inventory_repository: deleted orphan inventory id=$id', name: 'inventory_repository');
                }
              } catch (e, st) {
                developer.log('inventory_repository: failed deleting id=$id error=$e', name: 'inventory_repository', error: e, stackTrace: st);
              }
            }
          } else {
            developer.log('inventory_repository: skipping malformed raw inventory id=$id pid_type=${pid.runtimeType} wid_type=${wid.runtimeType} pid_val=${pid?.toString()}', name: 'inventory_repository');
          }
        } catch (e, st) {
          developer.log('inventory_repository: cleanup raw row error err=$e', name: 'inventory_repository', error: e, stackTrace: st);
        }
      }
    } catch (e, st) {
      developer.log('inventory_repository: cleanup error $e', name: 'inventory_repository', error: e, stackTrace: st);
    }
  }

  @override
  Future<Either<Failure, bool>> createInventory(InventoryData i) async {
    try {
  developer.log('inventory:create - inserting local: ${i.id}', name: 'inventory_repository');
      await local.insertOrUpdateInventory(i);
      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          await remote.createInventory(i);
          try {
            await syncService?.syncLocalToRemote();
          } catch (_) {}
        } catch (_) {}
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<InventoryData>>> getAllInventory() async {
    try {
      final inv = await local.getAllInventory();
      return Right(inv);
    } catch (e) {
      // If Drift mapping fails (e.g. FormatException on updated_at), fall back
      // to a raw fetch and map defensively to InventoryData so the app can
      // continue operating.
      try {
        developer.log('inventory_repository: getAllInventory drift failed, falling back to raw fetch e=$e', name: 'inventory_repository', error: e);
        final raw = await local.getAllInventoryRaw();
        final List<InventoryData> mapped = [];
        DateTime? tryParseUpdatedAt(dynamic rawVal) {
          try {
            if (rawVal == null) return null;
            if (rawVal is DateTime) return rawVal;
            final s = rawVal.toString().trim();
            if (s.isEmpty) return null;
            // If it's a pure integer string, try interpret as epoch seconds or ms
            if (RegExp(r'^\d+\$').hasMatch(s)) {
              try {
                final asInt = int.parse(s);
                // Heuristic: if > 10^12 assume milliseconds, else seconds
                if (asInt > 1000000000000) {
                  return DateTime.fromMillisecondsSinceEpoch(asInt, isUtc: true);
                } else {
                  return DateTime.fromMillisecondsSinceEpoch(asInt * 1000, isUtc: true);
                }
              } catch (_) {
                // fall through
              }
            }
            // Common DB datetime formats: "YYYY-MM-DD HH:MM:SS" or ISO
            // If there's a space between date and time, replace with 'T' to
            // help DateTime.tryParse handle it consistently.
            String norm = s.replaceFirst(' ', 'T');
            // Remove fractional seconds or timezone names that break parsing
            // keep numbers, '-', 'T', ':', '.', '+', 'Z'
            // If parsing fails, fall back to null.
            final dt = DateTime.tryParse(norm);
            if (dt != null) return dt;
            // Try removing trailing non-numeric chars
            final cleaned = norm.replaceAll(RegExp(r"[^0-9T:\-+.Z]"), '');
            return DateTime.tryParse(cleaned);
          } catch (_) {
            return null;
          }
        }

        for (final row in raw) {
          try {
            final id = row['id']?.toString() ?? '';
            final productId = row['product_id']?.toString() ?? '';
            final warehouseId = row['warehouse_id']?.toString() ?? '';
            final qtyRaw = row['quantity'];
            final int qty = qtyRaw is int ? qtyRaw : int.tryParse(qtyRaw?.toString() ?? '') ?? 0;
            final updatedAt = tryParseUpdatedAt(row['updated_at']);
            if (id.isEmpty) {
              continue;
            }
            mapped.add(InventoryData(id: id, productId: productId, warehouseId: warehouseId, quantity: qty, updatedAt: updatedAt));
          } catch (e2, st2) {
            developer.log('inventory_repository: failed mapping raw row err=$e2', name: 'inventory_repository', error: e2, stackTrace: st2);
            // skip row
          }
        }
        return Right(mapped);
      } catch (e2) {
        return Left(Failure(e2.toString()));
      }
    }
  }

  @override
  Future<Either<Failure, bool>> updateInventory(InventoryData i) async {
    try {
      await local.insertOrUpdateInventory(i);
      try {
        await remote.updateInventory(i);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteInventory(String id) async {
    try {
      developer.log('inventory_repository: delete start id=$id', name: 'inventory_repository');
      // Delete locally first
      try {
        await local.deleteInventory(id);
        developer.log('inventory_repository: local delete succeeded id=$id', name: 'inventory_repository');
      } catch (e, st) {
        developer.log('inventory_repository: local delete failed id=$id error=$e', name: 'inventory_repository', error: e, stackTrace: st);
        // proceed to try remote delete as fallback
      }
      // Then try remote delete
      try {
        await remote.deleteInventory(id);
        developer.log('inventory_repository: remote delete requested id=$id', name: 'inventory_repository');
      } catch (e, st) {
        developer.log('inventory_repository: remote delete failed id=$id error=$e', name: 'inventory_repository', error: e, stackTrace: st);
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
