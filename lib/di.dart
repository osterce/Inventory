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
// Products & Employees (new offline-first entities)
import 'core/data/datasources/products_local_data_source.dart';
import 'core/data/datasources/products_remote_data_source.dart';
import 'core/data/repository/products_repository.dart';
// Product use-cases
import 'features/product_management/domain/use_cases/create_product.dart';
import 'features/product_management/domain/use_cases/get_products.dart';
import 'features/product_management/domain/use_cases/update_product.dart';
import 'features/product_management/domain/use_cases/delete_product.dart';
import 'features/product_management/presentation/bloc/product_bloc.dart';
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
// user management feature imports
import 'features/user_management/data/datasources/user_local_data_source.dart';
import 'features/user_management/data/datasources/user_remote_data_source.dart';
import 'features/user_management/data/repository/user_repository_impl.dart';
import 'features/user_management/domain/repositories/user_repository.dart';
import 'features/user_management/domain/use_cases/create_user.dart';
import 'features/user_management/domain/use_cases/get_users.dart';
import 'features/user_management/domain/use_cases/update_user.dart';
import 'features/user_management/domain/use_cases/delete_user.dart';
import 'features/user_management/presentation/bloc/user_bloc.dart';
// role management
import 'features/role_management/data/datasources/role_local_data_source.dart';
import 'features/role_management/data/datasources/role_remote_data_source.dart';
import 'features/role_management/data/repository/role_repository_impl.dart';
import 'features/role_management/domain/repositories/role_repository.dart';
import 'features/role_management/domain/use_cases/create_role.dart';
import 'features/role_management/domain/use_cases/get_roles.dart';
import 'features/role_management/domain/use_cases/update_role.dart';
import 'features/role_management/domain/use_cases/delete_role.dart';
import 'features/role_management/presentation/bloc/role_bloc.dart';
// Branch management
import 'features/branch_management/data/datasources/branch_local_data_source.dart';
import 'features/branch_management/data/datasources/branch_remote_data_source.dart';
import 'features/branch_management/data/repository/branch_repository_impl.dart';
import 'features/branch_management/domain/repositories/branch_repository.dart';
import 'features/branch_management/domain/use_cases/create_branch.dart';
import 'features/branch_management/domain/use_cases/get_branches.dart';
import 'features/branch_management/domain/use_cases/update_branch.dart';
import 'features/branch_management/domain/use_cases/delete_branch.dart';
import 'features/branch_management/presentation/bloc/branch_bloc.dart';
// Warehouse management imports
import 'features/warehouse_management/data/datasources/warehouse_local_data_source.dart';
import 'features/warehouse_management/data/datasources/warehouse_remote_data_source.dart';
import 'features/warehouse_management/data/datasources/warehouse_branch_dao.dart';
import 'features/warehouse_management/data/repository/warehouse_repository_impl.dart';
import 'features/warehouse_management/domain/repositories/warehouse_repository.dart';
import 'features/warehouse_management/domain/use_cases/create_warehouse.dart';
import 'features/warehouse_management/domain/use_cases/get_warehouses.dart';
import 'features/warehouse_management/domain/use_cases/update_warehouse.dart';
import 'features/warehouse_management/domain/use_cases/delete_warehouse.dart';
import 'features/warehouse_management/presentation/bloc/warehouse_bloc.dart';
// Sales feature
import 'core/data/datasources/sales_local_data_source.dart';
import 'core/data/datasources/sales_remote_data_source.dart';
import 'core/data/repository/sales_repository.dart';
import 'features/sales/domain/use_cases/create_sale.dart';
import 'features/sales/domain/use_cases/get_sales.dart';
import 'features/sales/domain/use_cases/update_sale.dart';
import 'features/sales/domain/use_cases/delete_sale.dart';
import 'features/sales/domain/use_cases/initialize_new_sale.dart';
import 'features/sales/presentation/bloc/sales_bloc.dart';
// Employee feature
// Inventory feature
import 'features/inventory_management/domain/use_cases/create_inventory.dart';
import 'features/inventory_management/domain/use_cases/get_inventory.dart';
import 'features/inventory_management/domain/use_cases/update_inventory.dart';
import 'features/inventory_management/domain/use_cases/delete_inventory.dart';
import 'features/inventory_management/presentation/bloc/inventory_bloc.dart';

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
  // Products
  sl.registerLazySingleton<ProductsLocalDataSource>(() => ProductsLocalDataSourceImpl(appDb));
  sl.registerLazySingleton<ProductsRemoteDataSource>(() => ProductsRemoteDataSourceImpl(Supabase.instance.client));
  // Provide optional sync/connectivity to products repository
  sl.registerLazySingleton<ProductsRepository>(() => ProductsRepositoryImpl(
    local: sl.get<ProductsLocalDataSource>(),
    remote: sl.get<ProductsRemoteDataSource>(),
    syncService: sl.get<SyncService>(),
    connectivity: sl.get<Connectivity>(),
  ));
  // Product use-cases
  sl.registerLazySingleton<CreateProduct>(() => CreateProduct(sl.get<ProductsRepository>()));
  sl.registerLazySingleton<GetProducts>(() => GetProducts(sl.get<ProductsRepository>()));
  sl.registerLazySingleton<UpdateProduct>(() => UpdateProduct(sl.get<ProductsRepository>()));
  sl.registerLazySingleton<DeleteProduct>(() => DeleteProduct(sl.get<ProductsRepository>()));
  // Product Bloc
  sl.registerFactory(() => ProductBloc(
    createProduct: sl.get<CreateProduct>(),
    getProducts: sl.get<GetProducts>(),
    updateProduct: sl.get<UpdateProduct>(),
    deleteProduct: sl.get<DeleteProduct>(),
  ));

  // Employees feature removed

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
      syncService: sl.get<SyncService>(),
      connectivity: sl.get<Connectivity>(),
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
  // User management feature
  sl.registerLazySingleton<UserLocalDataSource>(() => UserLocalDataSourceImpl(appDb));
  sl.registerLazySingleton<UserRemoteDataSource>(() => UserRemoteDataSourceImpl(Supabase.instance.client));

  sl.registerLazySingleton<UserRepository>(
    () => UserRepositoryImpl(
      local: sl.get<UserLocalDataSource>(),
      remote: sl.get<UserRemoteDataSource>(),
      syncService: sl.get<SyncService>(),
      connectivity: sl.get<Connectivity>(),
    ),
  );

  // Use cases
  sl.registerLazySingleton<CreateUser>(() => CreateUser(sl.get<UserRepository>()));
  sl.registerLazySingleton<GetUsers>(() => GetUsers(sl.get<UserRepository>()));
  sl.registerLazySingleton<UpdateUser>(() => UpdateUser(sl.get<UserRepository>()));
  sl.registerLazySingleton<DeleteUser>(() => DeleteUser(sl.get<UserRepository>()));

  // Bloc
  // Use a lazy singleton so the same UserBloc instance is shared across user routes
  sl.registerLazySingleton<UserBloc>(() => UserBloc(
        createUser: sl.get<CreateUser>(),
        getUsers: sl.get<GetUsers>(),
        updateUser: sl.get<UpdateUser>(),
        deleteUser: sl.get<DeleteUser>(),
      ));

  // Role management feature
  sl.registerLazySingleton<RoleLocalDataSource>(() => RoleLocalDataSourceImpl(appDb));
  sl.registerLazySingleton<RoleRemoteDataSource>(() => RoleRemoteDataSourceImpl(Supabase.instance.client));

  sl.registerLazySingleton<RoleRepository>(() => RoleRepositoryImpl(
    local: sl.get<RoleLocalDataSource>(),
    remote: sl.get<RoleRemoteDataSource>(),
    syncService: sl.get<SyncService>(),
    connectivity: sl.get<Connectivity>(),
  ));

  sl.registerLazySingleton<CreateRole>(() => CreateRole(sl.get<RoleRepository>()));
  sl.registerLazySingleton<GetRoles>(() => GetRoles(sl.get<RoleRepository>()));
  sl.registerLazySingleton<UpdateRole>(() => UpdateRole(sl.get<RoleRepository>()));
  sl.registerLazySingleton<DeleteRole>(() => DeleteRole(sl.get<RoleRepository>()));

  sl.registerLazySingleton<RoleBloc>(() => RoleBloc(
    createRole: sl.get<CreateRole>(),
    getRoles: sl.get<GetRoles>(),
    updateRole: sl.get<UpdateRole>(),
    deleteRole: sl.get<DeleteRole>(),
  ));

  // Employee management use-cases and bloc
  // Employee management use-cases and bloc removed

  // Inventory management use-cases and bloc
  sl.registerLazySingleton<CreateInventory>(() => CreateInventory(sl.get<InventoryRepository>()));
  sl.registerLazySingleton<GetInventory>(() => GetInventory(sl.get<InventoryRepository>()));
  sl.registerLazySingleton<UpdateInventory>(() => UpdateInventory(sl.get<InventoryRepository>()));
  sl.registerLazySingleton<DeleteInventory>(() => DeleteInventory(sl.get<InventoryRepository>()));
  sl.registerFactory<InventoryBloc>(() => InventoryBloc(
    createInventory: sl.get<CreateInventory>(),
    getInventory: sl.get<GetInventory>(),
    updateInventory: sl.get<UpdateInventory>(),
    deleteInventory: sl.get<DeleteInventory>(),
  ));

  // Sales management registrations
  sl.registerLazySingleton(() => SalesLocalDataSource(appDb));
  sl.registerLazySingleton(() => SalesRemoteDataSource(Supabase.instance.client));
  sl.registerLazySingleton<SalesRepository>(() => SalesRepositoryImpl(
    local: sl.get(),
    remote: sl.get(),
    inventoryLocal: sl.get<InventoryLocalDataSource>(),
    syncService: sl.get<SyncService>(),
    connectivity: sl.get<Connectivity>(),
  ));

  sl.registerLazySingleton<CreateSale>(() => CreateSale(sl.get<SalesRepository>()));
  sl.registerLazySingleton<GetSales>(() => GetSales(sl.get<SalesRepository>()));
  sl.registerLazySingleton<UpdateSale>(() => UpdateSale(sl.get<SalesRepository>()));
  sl.registerLazySingleton<DeleteSale>(() => DeleteSale(sl.get<SalesRepository>()));

  // Sales initialization helper (prefill New Sale form)
  sl.registerLazySingleton(() => InitializeNewSale());

  sl.registerFactory(() => SalesBloc(
    createSale: sl.get<CreateSale>(),
    getSales: sl.get<GetSales>(),
    updateSale: sl.get<UpdateSale>(),
    deleteSale: sl.get<DeleteSale>(),
  ));

  // Branch management
  sl.registerLazySingleton<BranchLocalDataSource>(() => BranchLocalDataSourceImpl(appDb));
  sl.registerLazySingleton<BranchRemoteDataSource>(() => BranchRemoteDataSourceImpl(Supabase.instance.client));

  sl.registerLazySingleton<BranchRepository>(() => BranchRepositoryImpl(
    local: sl.get<BranchLocalDataSource>(),
    remote: sl.get<BranchRemoteDataSource>(),
    syncService: sl.get<SyncService>(),
    connectivity: sl.get<Connectivity>(),
  ));

  sl.registerLazySingleton<CreateBranch>(() => CreateBranch(sl.get<BranchRepository>()));
  sl.registerLazySingleton<GetBranches>(() => GetBranches(sl.get<BranchRepository>()));
  sl.registerLazySingleton<UpdateBranch>(() => UpdateBranch(sl.get<BranchRepository>()));
  sl.registerLazySingleton<DeleteBranch>(() => DeleteBranch(sl.get<BranchRepository>()));

  sl.registerLazySingleton<BranchBloc>(() => BranchBloc(
    createBranch: sl.get<CreateBranch>(),
    getBranches: sl.get<GetBranches>(),
    updateBranch: sl.get<UpdateBranch>(),
    deleteBranch: sl.get<DeleteBranch>(),
  ));

  // Warehouse management
  // WarehouseBranches DAO (manages many-to-many mappings)
  sl.registerLazySingleton<WarehouseBranchDao>(() => WarehouseBranchDao(db: appDb));
  sl.registerLazySingleton<WarehouseLocalDataSource>(() => WarehouseLocalDataSourceImpl(appDb, sl.get<WarehouseBranchDao>()));
  sl.registerLazySingleton<WarehouseRemoteDataSource>(() => WarehouseRemoteDataSourceImpl(Supabase.instance.client));

  sl.registerLazySingleton<WarehouseRepository>(() => WarehouseRepositoryImpl(
    local: sl.get<WarehouseLocalDataSource>(),
    remote: sl.get<WarehouseRemoteDataSource>(),
    syncService: sl.get<SyncService>(),
    connectivity: sl.get<Connectivity>(),
    branchDao: sl.get<WarehouseBranchDao>(),
  ));

  sl.registerLazySingleton<CreateWarehouse>(() => CreateWarehouse(sl.get<WarehouseRepository>()));
  sl.registerLazySingleton<GetWarehouses>(() => GetWarehouses(sl.get<WarehouseRepository>()));
  sl.registerLazySingleton<UpdateWarehouse>(() => UpdateWarehouse(sl.get<WarehouseRepository>()));
  sl.registerLazySingleton<DeleteWarehouse>(() => DeleteWarehouse(sl.get<WarehouseRepository>()));

  sl.registerLazySingleton<WarehouseBloc>(() => WarehouseBloc(
    createWarehouse: sl.get<CreateWarehouse>(),
    getWarehouses: sl.get<GetWarehouses>(),
    updateWarehouse: sl.get<UpdateWarehouse>(),
    deleteWarehouse: sl.get<DeleteWarehouse>(),
  ));
}

