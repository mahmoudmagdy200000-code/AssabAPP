import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/utils/api_result.dart';
import 'package:assab/core/utils/future_api_result.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/smart_comparison_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/entities/smart_comparison_entity.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/enums/brand_owner_smart_compare_type_enum.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/repositories/brand_owner_smart_comparison_repository.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/usecases/export_smart_comparison_usecase.dart';
import 'package:assab/features/brand_owner_financial_reporting/domain/usecases/get_smart_comparison_usecase.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/cubit/export_smart_comparison_cubit.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/cubit/smart_comparison_cubit.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/screens/brand_owner_smart_comparisons_screen.dart';
import 'package:assab/features/brand_owner_financial_reporting/presentation/widgets/brand_owner_compare_tow_branches_chart_widget.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _singleBranchPayload = <String, dynamic>{
  'data': {
    'year': 2026,
    'month': 12,
    'compared_year': 2026,
    'compared_month': 12,
    'month_name': 'December',
    'compared_month_name': 'December',
    'type': 'branch',
    'branch_id': 'branch-1',
    'branch_name': 'Main Branch',
    'compared_branch_id': null,
    'compared_branch_name': null,
    'summary': {
      'total_sales': 500,
      'total_profitability': 200,
      'total_profitability_percentage': 40,
      'net_profit_percentage': 20,
      'profit_margin_percentage': 20,
    },
    'chart_data': {
      'main_month': 12,
      'main_year': 2026,
      'main_value': 500,
      'compared_month': 12,
      'compared_year': 2026,
      'compared_value': 0,
    },
  },
};

class _FakeSmartComparisonRepository
    implements BrandOwnerSmartComparisonRepository {
  final SmartComparisonEntity entity;

  _FakeSmartComparisonRepository(this.entity);

  @override
  FutureApiResult<SmartComparisonEntity> getSmartComparison({
    int? year,
    int? month,
    int? comparedYear,
    int? comparedMonth,
    required BrandOwnerSmartCompareTypeEnum type,
    required String? branchId,
    String? comparedBranchId,
  }) async => ApiResult.success(entity);

  @override
  FutureApiResult<String> exportSmartComparison({
    required int year,
    required int month,
    required int comparedYear,
    required int comparedMonth,
    required BrandOwnerSmartCompareTypeEnum type,
    required String branchId,
    String? comparedBranchId,
    required String formatType,
  }) async => ApiResult.success('https://example.test/report.xlsx');

  @override
  FutureApiResult<void> emailSmartComparison({
    required int year,
    required int month,
    required int comparedYear,
    required int comparedMonth,
    required BrandOwnerSmartCompareTypeEnum type,
    required String branchId,
    String? comparedBranchId,
    required String email,
  }) async => ApiResult.success(null);
}

SmartComparisonModel _singleBranchModel({
  String? comparedBranchId,
  String? comparedBranchName,
}) {
  final payload = Map<String, dynamic>.from(_singleBranchPayload);
  final data = Map<String, dynamic>.from(payload['data'] as Map);
  data['compared_branch_id'] = comparedBranchId;
  data['compared_branch_name'] = comparedBranchName;
  payload['data'] = data;
  return SmartComparisonModel.fromJson(payload);
}

Widget _buildTestApp({
  required SmartComparisonEntity entity,
  required Locale locale,
}) {
  final repository = _FakeSmartComparisonRepository(entity);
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
          BlocProvider<SmartComparisonCubit>(
            create: (_) => SmartComparisonCubit(
              GetSmartComparisonUseCase(repository),
            ),
          ),
          BlocProvider<ExportSmartComparisonCubit>(
            create: (_) => ExportSmartComparisonCubit(
              ExportSmartComparisonUseCase(repository),
            ),
          ),
        ],
        child: const BrandOwnerSmartComparisonsScreen(),
      ),
    ),
  );
}

void _expectNoUnexpectedRenderError(WidgetTester tester) {
  final exception = tester.takeException();
  expect(exception, isNull);
}

void main() {
  test('single-branch API response keeps null comparator and zero sentinel', () {
    final model = _singleBranchModel();

    expect(model.comparedBranchId, isNull);
    expect(model.comparedBranchName, isNull);
    expect(model.chartData.comparedValue, 0);
  });

  for (final locale in const [Locale('ar'), Locale('en')]) {
    testWidgets(
      'one-branch response shows unavailable without a comparison chart (${locale.languageCode})',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _buildTestApp(entity: _singleBranchModel(), locale: locale),
        );
        await tester.pumpAndSettle();

        _expectNoUnexpectedRenderError(tester);
        final context = tester.element(
          find.byType(BrandOwnerSmartComparisonsScreen),
        );
        expect(find.text(S.of(context).unavailable), findsOneWidget);
        expect(
          find.byType(BrandOwnerCompareTwoBranchesChartWidget),
          findsNothing,
        );
      },
    );
  }

  testWidgets('a real comparison branch with zero sales remains zero', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _buildTestApp(
        entity: _singleBranchModel(
          comparedBranchId: 'branch-2',
          comparedBranchName: 'Second Branch',
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    _expectNoUnexpectedRenderError(tester);
    expect(find.text('Second Branch'), findsNWidgets(2));
    expect(find.text('0'), findsWidgets);
    expect(find.byType(BrandOwnerCompareTwoBranchesChartWidget), findsOneWidget);
  });
}
