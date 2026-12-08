import 'package:assab/core/responsive/app_responsive.dart';
import 'package:assab/core/theme/light_theme.dart';
import 'package:assab/features/shift_module_features/shift_management/data/data_source/shift_management_remote_data_source.dart';
import 'package:assab/features/shift_module_features/shift_management/data/mapper/shift/variance_details/handover_variance_details_mapper.dart';
import 'package:assab/features/shift_module_features/shift_management/data/model/shift/shift_details/variance/variance_details_response_model.dart';
import 'package:assab/features/shift_module_features/shift_management/data/repository/shift_management_repository_imp.dart';
import 'package:assab/features/shift_module_features/shift_management/domain/entity/shift/variance_details/handover_variance_details_entity.dart';
import 'package:assab/features/shift_module_features/shift_management/presentation/logic/shifts/variance/variance_cubit.dart';
import 'package:assab/features/shift_module_features/shift_management/presentation/ui/widgets/variance/variance_details_bottom_sheet_widget.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _recordedVariancePayload = <String, dynamic>{
  'success': true,
  'message': 'Variance details retrieved successfully',
  'data': {
    'has_variance': true,
    'variance_recorded': true,
    'variance': {
      'responsibility_type': 'other_factors',
      'current_cashier_amount': 0.0,
      'other_cashiers': <dynamic>[],
      'reason': 'counted cash exceeded expected cash',
      'supporting_files': <dynamic>[],
      'total_variance_amount': 10.0,
      'variance_type': 'Over',
    },
  },
};

class _UnusedRemoteDataSource implements ShiftManagementRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestVarianceCubit extends VarianceCubit {
  _TestVarianceCubit(this._details)
    : super(ShiftManagementRepositoryImp(_UnusedRemoteDataSource()));

  final HandoverVarianceDetailsEntity? _details;

  @override
  Future<void> getVarianceDetails(String shiftId) async {
    emit(VarianceLoaded(_details));
  }
}

Widget _wrap(VarianceCubit cubit) => MaterialApp(
  theme: ThemeData(extensions: LightTheme.extension),
  locale: const Locale('en'),
  localizationsDelegates: const [
    S.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: S.delegate.supportedLocales,
  home: Builder(
    builder: (context) {
      AppResponsive.init(context, designWidth: 390, designHeight: 844);
      return BlocProvider.value(
        value: cubit,
        child: const Scaffold(
          body: VarianceDetailsBottomSheetWidget(
            shiftId: 'cashier-shift-1',
            handoverAmount: 90,
            varianceAmount: 10,
          ),
        ),
      );
    },
  ),
);

void main() {
  testWidgets(
    'recorded backend variance response maps and renders its details',
    (tester) async {
      final response = VarianceResponseModel.fromJson(_recordedVariancePayload);
      final details = response.data.variance!.toEntity();
      final cubit = _TestVarianceCubit(details);

      await tester.pumpWidget(_wrap(cubit));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('No variance details available'), findsNothing);
      expect(find.text('counted cash exceeded expected cash'), findsOneWidget);
      expect(details.currentCashierAmount, 0);
      expect(details.totalVarianceAmount, 10);
    },
  );

  testWidgets('null variance payload renders the existing empty state', (
    tester,
  ) async {
    final cubit = _TestVarianceCubit(null);

    await tester.pumpWidget(_wrap(cubit));
    await tester.pumpAndSettle();

    expect(find.text('No variance details available'), findsOneWidget);
  });
}
