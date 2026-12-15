import 'package:final_rental_app2/splash/Splash_screen.dart';
import 'package:final_rental_app2/translation/App Strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    AppStrings.setTranslations({});
    SharedPreferences.setMockInitialValues({'language_dialog_answered': true});
  });

  tearDown(() => AppStrings.setTranslations({}));

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('splash fits a ${size.width} x ${size.height} screen', (
      tester,
    ) async {
      _configureView(tester, size);
      await tester.pumpWidget(_splashApp());
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump(const Duration(milliseconds: 650));

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text(AppStrings.s('hizi')), findsOneWidget);
      expect(
        tester.getCenter(find.text(AppStrings.s('hizi'))).dx,
        closeTo(size.width / 2, 1),
      );
      expect(tester.takeException(), isNull);

      await _disposeSplash(tester);
    });
  }

  testWidgets('splash supports RTL and large translated text', (tester) async {
    _configureView(tester, const Size(320, 568));
    AppStrings.setTranslations({
      'splash_rentals_reimagined': 'الإيجارات بأسلوب جديد',
      'splash_unlock_next_move': 'افتح الباب لخطوتك القادمة.',
      'properties_and_vehicles_near_you':
          'العقارات والمركبات المتاحة للإيجار بالقرب منك',
    });
    await tester.pumpWidget(
      _splashApp(textDirection: TextDirection.rtl, textScale: 2),
    );
    await tester.pump(const Duration(milliseconds: 1300));

    expect(
      Directionality.of(tester.element(find.byType(SplashScreen))),
      TextDirection.rtl,
    );
    expect(find.text(AppStrings.s('hizi')), findsOneWidget);
    expect(find.text(AppStrings.s('splash_unlock_next_move')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _disposeSplash(tester);
  });

  testWidgets('reduced motion shows the brand without ongoing animation', (
    tester,
  ) async {
    await tester.pumpWidget(_splashApp(reduceMotion: true));
    await tester.pump();

    expect(find.text(AppStrings.s('hizi')), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);

    await _disposeSplash(tester);
  });

  testWidgets('disposing the splash cancels its pending navigation', (
    tester,
  ) async {
    final routes = <RouteSettings>[];
    await tester.pumpWidget(_splashApp(onNavigate: routes.add));
    await tester.pump(const Duration(milliseconds: 300));
    await _disposeSplash(tester);

    expect(routes, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
    // End before the navigation deadline so the test harness also catches
    // a startup timer that was left pending when the widget was removed.
  });

  testWidgets('a first visit continues to location setup after the splash', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language_dialog_answered': true,
      'firstTime': true,
    });
    final routes = <RouteSettings>[];
    await tester.pumpWidget(_splashApp(onNavigate: routes.add));
    await tester.pump(const Duration(milliseconds: 1700));
    expect(routes, isEmpty);
    await _finishNavigation(tester);

    expect(routes.map((route) => route.name), ['/location']);
    expect(find.text('/location'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(tester.takeException(), isNull);

    await _disposeSplash(tester);
  });

  testWidgets('a returning visit passes the saved location to home', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language_dialog_answered': true,
      'firstTime': false,
      'country': 'Germany',
      'state': 'Berlin',
      'city': 'Berlin',
    });
    final routes = <RouteSettings>[];
    await tester.pumpWidget(_splashApp(onNavigate: routes.add));
    await tester.pump(const Duration(milliseconds: 1700));
    expect(routes, isEmpty);
    await _finishNavigation(tester);

    expect(routes.map((route) => route.name), ['/home']);
    expect(routes.single.arguments, {
      'country': 'Germany',
      'state': 'Berlin',
      'city': 'Berlin',
    });
    expect(find.text('/home'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(tester.takeException(), isNull);

    await _disposeSplash(tester);
  });

  testWidgets('an incomplete saved location returns to location setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language_dialog_answered': true,
      'firstTime': false,
      'country': 'Germany',
      'state': 'Berlin',
    });
    final routes = <RouteSettings>[];
    await tester.pumpWidget(_splashApp(onNavigate: routes.add));
    await tester.pump(const Duration(milliseconds: 1700));
    await _finishNavigation(tester);

    expect(routes.map((route) => route.name), ['/location']);
    expect(tester.takeException(), isNull);

    await _disposeSplash(tester);
  });
}

Widget _splashApp({
  TextDirection textDirection = TextDirection.ltr,
  double textScale = 1,
  bool reduceMotion = false,
  ValueChanged<RouteSettings>? onNavigate,
}) {
  return MaterialApp(
    home: const SplashScreen(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduceMotion,
      ),
      child: Directionality(textDirection: textDirection, child: child!),
    ),
    onGenerateRoute: (settings) {
      onNavigate?.call(settings);
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Scaffold(body: Center(child: Text(settings.name!))),
      );
    },
  );
}

void _configureView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _finishNavigation(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _disposeSplash(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}
