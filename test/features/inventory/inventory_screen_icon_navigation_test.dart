import 'package:assab/core/constants/app_assets.dart';
import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/routing/app_route_name.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/core/widgets/app_svg_button.dart';
import 'package:assab/features/inventory/data/repository/inventory_repository.dart';
import 'package:assab/features/inventory/presentation/cubit/get_inventory_requests/get_inventory_requests_cubit.dart';
import 'package:assab/features/inventory/presentation/screens/inventory_screen.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'InventoryScreen daily inventory icon and label navigate to the same route',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 2560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await getIt.reset();
      getIt.registerFactory<GetInventoryRequestsCubit>(
        () => GetInventoryRequestsCubit(_UnusedInventoryRepository()),
      );
      addTearDown(getIt.reset);

      final pushedRoutes = <String?>[];
      await tester.pumpWidget(
        AppResponsiveBuilder(
          designWidth: 1440,
          designHeight: 2560,
          builder: (_) => MaterialApp(
            navigatorKey: NavigationService.I.navigatorKey,
            theme: AppTheme.light,
            locale: const Locale('en'),
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.delegate.supportedLocales,
            onGenerateRoute: (settings) {
              pushedRoutes.add(settings.name);
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => Scaffold(body: Text('route:${settings.name}')),
              );
            },
            home: const InventoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = S.of(tester.element(find.byType(InventoryScreen)))
          .dailyInventoryValue;
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains(AppRouteName.dailyInventoryScreen));

      NavigationService.I.pop();
      await tester.pumpAndSettle();
      final icon = find.byWidgetPredicate(
        (widget) =>
            widget is AppSvgButton && widget.assetName == AppAssets.clockSvg,
      );
      expect(icon, findsOneWidget);
      await tester.tap(icon);
      await tester.pumpAndSettle();
      expect(
        pushedRoutes.where((route) => route == AppRouteName.dailyInventoryScreen),
        hasLength(2),
      );
    },
  );
}

class _UnusedInventoryRepository implements InventoryRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
