import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:final_rental_app2/main.dart';
import 'package:final_rental_app2/splash/Splash_screen.dart';
import 'package:final_rental_app2/translation/Translation%20Provider.dart';

void main() {
  testWidgets('app starts at the splash screen with its required provider', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => TranslationProvider(),
        child: const MyApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(SplashScreen), findsOneWidget);
  });
}
