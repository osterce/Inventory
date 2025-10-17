import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'di.dart';
import 'core/navigation/app_navigator.dart';
import 'features/login/presentation/bloc/login_bloc.dart';
import 'features/login/presentation/bloc/auth_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDI();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Use MultiBlocProvider so we can easily add more blocs
    return MultiBlocProvider(
      providers: [
        BlocProvider<LoginBloc>(create: (_) => sl.get<LoginBloc>()),
        BlocProvider<AuthBloc>(create: (_) => sl.get<AuthBloc>()),
        // add more BlocProviders here when new blocs are registered in DI
      ],
      child: const AppNavigator(),
    );
  }
}
