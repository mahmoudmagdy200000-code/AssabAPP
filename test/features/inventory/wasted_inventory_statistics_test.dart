import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/inventory/presentation/screens/wasted_inventory_screen.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('waste statistics do not present hardcoded figures as actual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AppResponsiveBuilder(
        builder: (_) => MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.delegate.supportedLocales,
          home: const WastedInventoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('150'), findsNothing);
    expect(find.text('75'), findsNothing);
    expect(find.text('12'), findsNothing);
    expect(find.text('1'), findsNothing);
    expect(find.text('15%'), findsNothing);
    expect(find.text('8%'), findsNothing);
    expect(find.text('June 2024'), findsNothing);
    expect(find.text('Unavailable'), findsNWidgets(6));
    final screenContext = tester.element(find.byType(WastedInventoryScreen));
    expect(
      find.text(S.of(screenContext).wasteAndDamageRegistration),
      findsOneWidget,
    );
  });
}
