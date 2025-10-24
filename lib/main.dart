import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'di.dart';
import 'core/navigation/app_navigator.dart';
import 'features/login/presentation/bloc/login_bloc.dart';
import 'features/login/presentation/bloc/auth_bloc.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDI();
  // Ensure intl date symbols are available before using DateFormat in the app
  // This prevents LocaleDataException: call initializeDateFormatting(<locale>)
  try {
    await initializeDateFormatting();
  } catch (_) {
    // If initialization fails for some reason, we continue — DateFormat
    // may still work for basic locales, and errors will be logged elsewhere.
  }
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<LoginBloc>(create: (_) => sl.get<LoginBloc>()),
        BlocProvider<AuthBloc>(create: (_) => sl.get<AuthBloc>()),
      ],
      child: const AppNavigator(),
    );
  }
}
