import 'package:final_rental_app2/app_Token.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:final_rental_app2/splash/Splash_screen.dart';
import 'package:final_rental_app2/translation/Translation%20Provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';                                   // ← ADD THIS
import 'package:shared_preferences/shared_preferences.dart';
import 'features/auth/Loginpage.dart';
import 'features/home/home_screen.dart';
import 'features/listings/add-listning/add_listing_page.dart';
import 'features/listings/booking/booking_service.dart';
import 'firebase_options.dart';
import 'location/Locationsetupscreen.dart';
import 'package:firebase_core/firebase_core.dart';

import 'translation/App Strings.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await PushNotificationService.init();
  final user = FirebaseAuth.instance.currentUser;
  if (user != null) {
    await PushNotificationService.setUser(user.uid);
  }

  MobileAds.instance.updateRequestConfiguration(
    RequestConfiguration(
      testDeviceIds: ['513A335871C8F44DDD54AC3BD8434E1C'],
    ),
  );

  final translationProvider = TranslationProvider();
  await translationProvider.loadFromPrefs();
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,   // keeps data cached offline
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  runApp(
    ChangeNotifierProvider(
      create: (_) => translationProvider,
      child: const MyApp(),
    ),
  );
  unawaited(translationProvider.initializeTranslations());
  unawaited(MobileAds.instance.initialize().then((_) {}).catchError((Object error) {
    debugPrint('Mobile ads initialization failed: $error');
  }));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TranslationProvider>(); // ← READ provider

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppStrings.s("rental_app"),
      theme: ThemeData(
        primaryColor: kPrimary,
        scaffoldBackgroundColor: kBg,
      ),

      // ← ADD THIS: applies RTL globally for Arabic, Hebrew, etc.
      builder: (context, child) => Directionality(
        textDirection: tp.textDirection,
        child: child!,
      ),

      initialRoute: '/',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/':
            return MaterialPageRoute(
              builder: (context) => const SplashScreen(),
            );

          case '/location':
            return MaterialPageRoute(
              builder: (context) => const LocationSetupScreen(),
            );

          case '/home':
            final args = settings.arguments as Map<String, String>?;
            if (args == null ||
                args['country'] == null ||
                args['state'] == null ||
                args['city'] == null) {
              return MaterialPageRoute(
                builder: (context) => const LocationSetupScreen(),
              );
            }
            return MaterialPageRoute(
              builder: (context) => HomePage(
                country: args['country']!,
                state: args['state']!,
                city: args['city']!,
              ),
            );

          case '/login':
            final args = settings.arguments as Map<String, dynamic>?;
            return MaterialPageRoute(
              builder: (context) => LoginPage(
                redirectRoute: args?['redirectRoute'],
                redirectArguments: args?['redirectArguments'],
              ),
            );

          case '/add-listing':
            final args = settings.arguments as Map<String, dynamic>?;
            return MaterialPageRoute(
              builder: (context) => AddListingPage(
                type: args?['type'] ?? 'houses',
              ),
            );

          default:
            return MaterialPageRoute(
              builder: (context) => const SplashScreen(),
            );
        }
      },
    );
  }
}
