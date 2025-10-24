import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../features/login/presentation/screens/login_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/login/presentation/screens/register_screen.dart';
import '../../features/login/presentation/bloc/auth_bloc.dart';
import '../../di.dart';
import '../../features/user_management/presentation/bloc/user_bloc.dart';
import '../../features/user_management/presentation/screens/user_list_screen.dart';
import '../../features/user_management/presentation/screens/user_form_screen.dart';
import '../../features/user_management/presentation/screens/user_detail_screen.dart';
import '../../features/role_management/presentation/screens/role_list_screen.dart';
import '../../features/role_management/presentation/screens/role_form_screen.dart';
import '../../features/role_management/presentation/screens/role_detail_screen.dart';
import '../../features/role_management/presentation/bloc/role_bloc.dart';
import '../../features/branch_management/presentation/bloc/branch_bloc.dart';
import '../../features/branch_management/presentation/screens/branch_list_screen.dart';
import '../../features/branch_management/presentation/screens/branch_form_screen.dart';
import '../../features/branch_management/presentation/screens/branch_detail_screen.dart';
import '../../features/warehouse_management/presentation/bloc/warehouse_bloc.dart';
import '../../features/warehouse_management/presentation/screens/warehouse_list_screen.dart';
// Product / Inventory / Employees placeholders and blocs
import '../../features/product_management/presentation/screens/product_list_screen.dart';
import '../../features/product_management/presentation/screens/product_form_screen.dart';
import '../../features/product_management/presentation/bloc/product_bloc.dart';
import '../../features/inventory_management/presentation/bloc/inventory_bloc.dart';
import '../../features/inventory_management/presentation/screens/inventory_list_screen.dart';
import '../../features/inventory_management/presentation/screens/inventory_form_screen.dart';
import '../../features/sales/presentation/screens/sales_list_screen.dart';
import '../../features/sales/presentation/screens/sales_report_screen.dart';
import '../../features/sales/presentation/screens/sale_form_screen.dart';
import '../../features/sales/presentation/bloc/sales_bloc.dart';
// Reports screens
import '../../features/reports/presentation/screens/reports_selection_screen.dart';
import '../../features/reports/presentation/screens/sales_purchases_report_screen.dart';
import '../../features/reports/presentation/screens/transfers_report_screen.dart';
import '../../features/reports/presentation/screens/global_sales_today_screen.dart';

class AppNavigator extends StatelessWidget {
  const AppNavigator({super.key});

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthUnauthenticated) {
          try {
            final navState = AppNavigator.navigatorKey.currentState;
            if (navState != null) {
              navState.pushNamedAndRemoveUntil('/login', (route) => false);
            }
          } catch (_) {
            // Navigation failed silently
          }
        }
      },
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        title: 'Inventory App',
        initialRoute: '/login',
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const HomeScreen(),
          '/users': (context) => BlocProvider<UserBloc>.value(
                value: sl.get<UserBloc>(),
                child: const UserListScreen(),
              ),
          '/users/new': (context) => BlocProvider<UserBloc>.value(
                value: sl.get<UserBloc>(),
                child: UserFormScreen(user: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/users/detail': (context) => BlocProvider<UserBloc>.value(
                value: sl.get<UserBloc>(),
                child: UserDetailScreen(user: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/roles': (context) => BlocProvider<RoleBloc>.value(
                value: sl.get<RoleBloc>(),
                child: const RoleListScreen(),
              ),
          '/roles/new': (context) => BlocProvider<RoleBloc>.value(
                value: sl.get<RoleBloc>(),
                child: RoleFormScreen(role: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/roles/edit': (context) => BlocProvider<RoleBloc>.value(
                value: sl.get<RoleBloc>(),
                child: RoleFormScreen(role: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/roles/detail': (context) => BlocProvider<RoleBloc>.value(
                value: sl.get<RoleBloc>(),
                child: RoleDetailScreen(role: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/branches': (context) => BlocProvider<BranchBloc>.value(
                value: sl.get<BranchBloc>(),
                child: const BranchListScreen(),
              ),
          '/branches/new': (context) => BlocProvider<BranchBloc>.value(
                value: sl.get<BranchBloc>(),
                child: BranchFormScreen(branch: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/branches/detail': (context) => BlocProvider<BranchBloc>.value(
                value: sl.get<BranchBloc>(),
                child: BranchDetailScreen(branch: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/warehouses': (context) => BlocProvider<WarehouseBloc>.value(
                value: sl.get<WarehouseBloc>(),
                child: const WarehouseListScreen(),
              ),
          '/warehouses/new': (context) => BlocProvider<WarehouseBloc>.value(
                value: sl.get<WarehouseBloc>(),
                child: WarehouseFormScreen(warehouse: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          '/warehouses/detail': (context) => BlocProvider<WarehouseBloc>.value(
                value: sl.get<WarehouseBloc>(),
                child: WarehouseDetailScreen(warehouse: ModalRoute.of(context)!.settings.arguments as dynamic),
              ),
          // Product / Inventory / Employees placeholders
            '/products': (context) => BlocProvider<ProductBloc>.value(
                  value: sl.get<ProductBloc>(),
                  child: ProductListScreen(),
                ),
          '/products/new': (context) => const ProductFormScreen(),
          '/products/edit': (context) => ProductFormScreen(product: ModalRoute.of(context)!.settings.arguments as dynamic),
          '/inventory/new': (context) => const InventoryFormScreen(),
          '/inventory/edit': (context) => InventoryFormScreen(item: ModalRoute.of(context)!.settings.arguments as dynamic),
          '/inventory': (context) => BlocProvider<InventoryBloc>.value(
                value: sl.get<InventoryBloc>(),
                child: const InventoryListScreen(),
              ),
          '/sales': (context) => MultiBlocProvider(
                providers: [
                  BlocProvider<SalesBloc>.value(value: sl.get<SalesBloc>()),
                  BlocProvider<BranchBloc>.value(value: sl.get<BranchBloc>()),
                  BlocProvider<WarehouseBloc>.value(value: sl.get<WarehouseBloc>()),
                  BlocProvider<ProductBloc>.value(value: sl.get<ProductBloc>()),
                ],
                child: const SalesListScreen(),
              ),
      '/sales/new': (context) => const SaleFormScreen(),
      '/sales/report': (context) => const SalesReportScreen(),
          '/reports': (context) => const ReportsSelectionScreen(),
          '/reports/sales_purchases': (context) => const SalesPurchasesReportScreen(),
          '/reports/transfers': (context) => const TransfersReportScreen(),
          '/reports/global_sales_today': (context) => const GlobalSalesTodayScreen(),
          '/sales/detail': (context) => const SalesListScreen(),
          // '/employees' route removed (employee_management feature deleted)
        },
      ),
    );
  }
}

