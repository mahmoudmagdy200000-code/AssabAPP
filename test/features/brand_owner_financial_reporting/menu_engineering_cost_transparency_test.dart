import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/utils/api_result.dart';
import 'package:assab/core/utils/future_api_result.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/brand_owner_menu_engineering_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/entities/brand_owner_menu_engineering_entity.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/repositories/brand_owner_menu_engineering_repository.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/usecases/export_menu_engineering_usecase.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/usecases/get_menu_engineering_usecase.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/cubit/export_menu_engineering_cubit.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/cubit/menu_engineering_cubit.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/screens/brand_owner_menu_engineering_screen.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMenuEngineeringRepository
    implements BrandOwnerMenuEngineeringRepository {
  final MenuEngineeringEntity entity;

  _FakeMenuEngineeringRepository(this.entity);

  @override
  FutureApiResult<MenuEngineeringEntity> getMenuEngineering({
    int? year,
    int? month,
    int? comparedYear,
    int? comparedMonth,
    String? branchId,
  }) async {
    return ApiResult.success(entity);
  }

  @override
  FutureApiResult<String> exportMenuEngineering({
    required int year,
    required int month,
    required int comparedYear,
    required int comparedMonth,
    required String branchId,
  }) async {
    return ApiResult.success('https://example.com/report.pdf');
  }

  @override
  FutureApiResult<void> emailMenuEngineering({
    required int year,
    required int month,
    required int comparedYear,
    required int comparedMonth,
    required String branchId,
    required String email,
  }) async {
    return ApiResult.success(null);
  }
}

Map<String, dynamic> _basePayload({
  int? estimatedCostItemsCount = 2,
  int? poProxyCostItemsCount,
  int? approvedInvoiceCostItemsCount,
  bool includeNewProvenanceKeys = true,
}) {
  final data = <String, dynamic>{
    'year': 2026,
    'month': 12,
    'month_name': 'December',
    'compared_year': 2026,
    'compared_month': 11,
    'compared_month_name': 'November',
    'branch_id': 'branch-1',
    'branch_name': 'Main Branch',
    'estimated_cost_items_count': estimatedCostItemsCount,
    'puzzles': {'items_count': 1, 'percentage': 10.0, 'is_high_profitability': false},
    'stars': {'items_count': 5, 'percentage': 50.0, 'is_high_profitability': true},
    'dogs': {'items_count': 2, 'percentage': 20.0, 'is_high_profitability': false},
    'workhorses': {'items_count': 2, 'percentage': 20.0, 'is_high_profitability': true},
    'puzzles_category': {'items_count': 1, 'percentage': 10.0, 'amount': 100.0, 'amount_percentage': 10.0, 'items': []},
    'stars_category': {'items_count': 5, 'percentage': 50.0, 'amount': 500.0, 'amount_percentage': 50.0, 'items': []},
    'dogs_category': {'items_count': 2, 'percentage': 20.0, 'amount': 200.0, 'amount_percentage': 20.0, 'items': []},
    'workhorses_category': {'items_count': 2, 'percentage': 20.0, 'amount': 200.0, 'amount_percentage': 20.0, 'items': []},
  };
  if (includeNewProvenanceKeys) {
    data['po_proxy_cost_items_count'] = poProxyCostItemsCount;
    data['approved_invoice_cost_items_count'] = approvedInvoiceCostItemsCount;
  }
  return {'data': data};
}

Widget _buildTestApp({
  required MenuEngineeringEntity entity,
  required Locale locale,
}) {
  final repo = _FakeMenuEngineeringRepository(entity);
  return AppResponsiveBuilder(
    builder: (_) => MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.delegate.supportedLocales,
      home: MultiBlocProvider(
        providers: [
          BlocProvider<MenuEngineeringCubit>(
            create: (_) => MenuEngineeringCubit(GetMenuEngineeringUseCase(repo)),
          ),
          BlocProvider<ExportMenuEngineeringCubit>(
            create: (_) =>
                ExportMenuEngineeringCubit(ExportMenuEngineeringUseCase(repo)),
          ),
        ],
        child: const BrandOwnerMenuEngineeringScreen(),
      ),
    ),
  );
}

void main() {
  group('MenuEngineering cost provenance model', () {
    test(
      'parses approved invoice, PO proxy, and 40% estimated cost counts',
      () {
        final model = MenuEngineeringModel.fromJson(
          _basePayload(
            approvedInvoiceCostItemsCount: 5,
            poProxyCostItemsCount: 3,
            estimatedCostItemsCount: 2,
          ),
        );

        expect(model.approvedInvoiceCostItemsCount, 5);
        expect(model.poProxyCostItemsCount, 3);
        expect(model.estimatedCostItemsCount, 2);
      },
    );

    test(
      'preserves null provenance counts when older payloads omit new keys',
      () {
        final model = MenuEngineeringModel.fromJson(
          _basePayload(
            estimatedCostItemsCount: 4,
            includeNewProvenanceKeys: false,
          ),
        );

        expect(model.approvedInvoiceCostItemsCount, isNull);
        expect(model.poProxyCostItemsCount, isNull);
        expect(model.estimatedCostItemsCount, 4);
      },
    );
  });

  group('MenuEngineering cost provenance widget', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final width in const [320.0, 768.0, 1200.0]) {
        testWidgets(
          'renders all 3 provenance counts in ${locale.languageCode} at ${width.toInt()}px without overflow',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final entity = MenuEngineeringModel.fromJson(
              _basePayload(
                approvedInvoiceCostItemsCount: 5,
                poProxyCostItemsCount: 3,
                estimatedCostItemsCount: 2,
              ),
            );

            await tester.pumpWidget(_buildTestApp(entity: entity, locale: locale));
            await tester.pumpAndSettle();

            final context = tester.element(
              find.byType(BrandOwnerMenuEngineeringScreen),
            );
            final strings = S.of(context);

            expect(
              find.text(strings.menuEngineeringApprovedInvoiceCostsCount(5)),
              findsOneWidget,
            );
            expect(
              find.text(strings.menuEngineeringPoProxyCostsCount(3)),
              findsOneWidget,
            );
            expect(
              find.text(strings.menuEngineeringEstimatedCostsCount(2)),
              findsOneWidget,
            );

            final layoutError = tester.takeException();
            if (layoutError != null) fail(layoutError.toString());
          },
        );
      }
    }

    testWidgets(
      'legacy payload with missing provenance never displays approved invoice or PO proxy counts',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final entity = MenuEngineeringModel.fromJson(
          _basePayload(
            estimatedCostItemsCount: 4,
            includeNewProvenanceKeys: false,
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(entity: entity, locale: const Locale('en')),
        );
        await tester.pumpAndSettle();

        final context = tester.element(
          find.byType(BrandOwnerMenuEngineeringScreen),
        );
        final strings = S.of(context);

        expect(
          find.text('${strings.menuEngineeringDataBasis}4'),
          findsOneWidget,
        );
        expect(find.textContaining('Approved invoice costs'), findsNothing);
        expect(find.textContaining('PO price proxies'), findsNothing);

        final layoutError = tester.takeException();
        if (layoutError != null) fail(layoutError.toString());
      },
    );
  });
}
