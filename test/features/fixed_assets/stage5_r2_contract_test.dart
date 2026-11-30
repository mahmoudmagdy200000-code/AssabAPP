import 'package:assab/core/routing/app_route_name.dart';
import 'package:assab/core/routing/app_router.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_network_image.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_search_request.dart';
import 'package:assab/features/fixed_assets/domain/enums/fixed_assets_search_type.dart';
import 'package:assab/features/fixed_assets/domain/strategies/fixed_assets_transfer_types_strategy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FixedAssetsSearchRequest serializes query and sort_by cleanly', () {
    final reqWithQuery = FixedAssetsSearchRequest(
      searchType: FixedAssetsSearchType.general,
      query: 'Espresso',
      sortBy: 'value_desc',
    );
    expect(reqWithQuery.toJson(), {
      'search_type': 'general',
      'zone_id': null,
      'type_id': null,
      'employee_id': null,
      'date': null,
      'query': 'Espresso',
      'sort_by': 'value_desc',
    });

    final reqMinimal = FixedAssetsSearchRequest(
      searchType: FixedAssetsSearchType.general,
    );
    expect(reqMinimal.toJson(), {
      'search_type': 'general',
      'zone_id': null,
      'type_id': null,
      'employee_id': null,
      'date': null,
    });
  });

  test(
    'AppRouter.fixedAssetsReceiveAssetsScreen falls back safely when type is omitted',
    () {
      final routeWithoutType = AppRouter.generateRoute(
        const RouteSettings(
          name: AppRouteName.fixedAssetsReceiveAssetsScreen,
          arguments: {'requestId': 'req-123'},
        ),
      );
      expect(routeWithoutType, isNotNull);

      final routeWithBranchType = AppRouter.generateRoute(
        RouteSettings(
          name: AppRouteName.fixedAssetsReceiveAssetsScreen,
          arguments: {
            'requestId': 'req-456',
            'type': FromBranchTransferTypeStrategy(),
          },
        ),
      );
      expect(routeWithBranchType, isNotNull);
    },
  );

  testWidgets('AppNetworkImage renders neutral placeholder when image is empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppResponsiveBuilder(
        builder: (_) => MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: AppNetworkImage(image: '', width: 64, height: 64),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(find.byIcon(Icons.error), findsNothing);
  });
}
