import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'services/offline_map_service.dart';

void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      OfflineMapService.ensurePlatformRegistered();
      OfflineMapService.instance.configureNetwork();
    } catch (e) {
      debugPrint('[Main] OfflineMapService early setup error: $e');
    }

    // Catch any Flutter framework render errors gracefully without crashing
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('Caught Flutter Error: ${details.exception}');
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Container(
        color: const Color(0xFF131B26),
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'UI Layout Warning:',
                style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                '${details.exception}',
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ],
          ),
        ),
      );
    };

    // Set Android system bars to high-contrast dark theme
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF0F1722),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    runApp(const OfflineLocationApp());
  }, (error, stackTrace) {
    debugPrint('Caught Uncaught Zone Error: $error');
  });
}

class OfflineLocationApp extends StatelessWidget {
  const OfflineLocationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline GNSS Location Finder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF080D14),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFF00E676),
          surface: Color(0xFF0F1722),
          error: Color(0xFFFF5252),
          onPrimary: Color(0xFF080D14),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F1722),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
