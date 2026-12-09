import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppTheme.cardDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const SplittyApp());
}

class SplittyApp extends StatelessWidget {
  const SplittyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider()..loadFromStorage(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Splitty',
        theme: AppTheme.darkTheme,
        home: Consumer<AppProvider>(
          builder: (_, provider, __) {
            if (!provider.isLoaded) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (provider.profile == null) {
              return const OnboardingScreen();
            }
            return const HomeScreen();
          },
        ),
      ),
    );
  }
}
