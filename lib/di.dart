import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/data/local/database.dart';
import 'core/data/local/app_database.dart';
import 'core/data/datasources/inventory_local_data_source.dart';
import 'core/data/datasources/inventory_remote_data_source.dart';
import 'core/data/datasources/inventory_local_data_source_impl.dart';
import 'core/data/datasources/inventory_remote_data_source_impl.dart';
import 'core/data/repository/inventory_repository.dart';
import 'core/data/sync/sync_service.dart';
import 'features/login/data/datasources/login_remote_data_source.dart';
import 'features/login/data/datasources/login_local_data_source.dart';
import 'features/login/data/repository/login_repository.dart';
import 'features/login/domain/use_cases/login_user.dart';
import 'features/login/domain/use_cases/register_user.dart';
import 'features/login/presentation/bloc/login_bloc.dart';
import 'features/login/presentation/bloc/register_bloc.dart';
import 'features/login/domain/use_cases/logout_user.dart';
import 'features/login/presentation/bloc/auth_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final GetIt sl = GetIt.instance;

/// Initialize dependency injection. Call this early in `main()`.
Future<void> initDI() async {
  // Load environment variables (if not already loaded)
  // Load environment variables; make it optional so missing .env doesn't throw.
  // Ensure .env is loaded explicitly from project root; don't silently ignore missing file.
  if (!dotenv.isInitialized) {
    // Try to load and fail quietly if not present so we can check env vars explicitly.
    await dotenv.load();
  }

  // Supabase client
  final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
  final supabaseAnon = dotenv.env['SUPABASE_ANON_KEY'] ?? '';
  if (supabaseUrl.isEmpty || supabaseAnon.isEmpty) {
    // SUPABASE config missing; throw so startup fails loudly without debug logs
    // Throw a clear error so developer sees it during startup
    throw Exception('Missing SUPABASE_URL or SUPABASE_ANON_KEY in .env');
  }
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnon);
    sl.registerSingleton<SupabaseClient>(Supabase.instance.client);
  } catch (e) {
    // Initialization error (rethrow)
    rethrow;
  }

  // Connectivity
  sl.registerLazySingleton<Connectivity>(() => Connectivity());

  // Drift AppDatabase
  final connection = await openConnection();
  final appDb = AppDatabase(connection.executor);
  sl.registerSingleton<AppDatabase>(appDb);

  // Sync service
  // SyncService will attempt to sync against Supabase tables. By default it uses
  // the 'users' and 'branches' tables. You can override those names via
  // SUPABASE_USERS_TABLE and SUPABASE_BRANCHES_TABLE in your .env file if your
  // schema uses different table names. If the tables don't exist in Supabase
  // the service will skip syncing those entities and log a debug message.
  sl.registerLazySingleton<SyncService>(() => SyncService(appDb, Supabase.instance.client));

  // Placeholders: register datasources/repositories later
  // Register datasources
  sl.registerLazySingleton<InventoryLocalDataSource>(
    () => InventoryLocalDataSourceImpl(appDb),
  );

  sl.registerLazySingleton<InventoryRemoteDataSource>(
    () => InventoryRemoteDataSourceImpl(Supabase.instance.client),
  );

  // Register repository
  sl.registerLazySingleton<InventoryRepository>(
    () => InventoryRepositoryImpl(
      local: sl.get<InventoryLocalDataSource>(),
      remote: sl.get<InventoryRemoteDataSource>(),
    ),
  );

  // Secure storage
  sl.registerLazySingleton<FlutterSecureStorage>(() => const FlutterSecureStorage());

  // Login feature registrations
  sl.registerLazySingleton<LoginRemoteDataSource>(
    () => LoginRemoteDataSourceImpl(Supabase.instance.client),
  );

  sl.registerLazySingleton<LoginLocalDataSource>(
    () => LoginLocalDataSourceImpl(appDb, sl.get<FlutterSecureStorage>()),
  );

  sl.registerLazySingleton<LoginRepository>(
    () => LoginRepositoryImpl(
      remote: sl.get<LoginRemoteDataSource>(),
      local: sl.get<LoginLocalDataSource>(),
      db: sl.get<AppDatabase>(),
      connectivity: sl.get<Connectivity>(),
    ),
  );

  sl.registerLazySingleton<LoginUser>(
    () => LoginUser(sl.get<LoginRepository>()),
  );

  // Register user use case and bloc
  sl.registerLazySingleton<RegisterUser>(() => RegisterUser(sl.get<LoginRepository>()));
  sl.registerFactory(() => RegisterBloc(sl.get<RegisterUser>()));

  sl.registerLazySingleton<LogoutUser>(() => LogoutUser(sl.get<LoginRepository>()));

  // Bloc factory
  sl.registerFactory(() => LoginBloc(sl.get<LoginUser>()));
  sl.registerFactory(() => AuthBloc(sl.get<LogoutUser>()));
}

