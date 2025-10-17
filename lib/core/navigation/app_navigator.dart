import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../features/login/presentation/screens/login_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/login/presentation/screens/register_screen.dart';
import '../../features/login/presentation/bloc/auth_bloc.dart';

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
        navigatorKey: navigatorKey,
        title: 'Inventory App',
        initialRoute: '/login',
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const HomeScreen(),
        },
      ),
    );
  }
}
