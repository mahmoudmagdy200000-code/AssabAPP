import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/responsive/app_responsive.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/strategies/requests_order_status_strategy.dart';
import 'package:assab/core/strategies/requests_order_type_strategy.dart';
import 'package:assab/core/theme/light_theme.dart';
import 'package:assab/core/widgets/app_button.dart';
import 'package:assab/features/receive_goods/data/data_sources/receive_goods_remote_data_source.dart';
import 'package:assab/features/receive_goods/data/repository/receive_goods_repository.dart';
import 'package:assab/features/receive_goods/presentation/cubit/start_receive_order/start_receive_order_cubit.dart';
import 'package:assab/features/receive_goods/presentation/cubit/start_receive_order/start_receive_order_state.dart';
import 'package:assab/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedReceiveGoodsRemoteDataSource extends Fake
    implements ReceiveGoodsRemoteDataSource {}

class _ControlledStartReceiveOrderCubit extends StartReceiveOrderCubit {
  _ControlledStartReceiveOrderCubit()
    : super(ReceiveGoodsRepository(_UnusedReceiveGoodsRemoteDataSource()));

  int closeCalls = 0;

  @override
  Future<void> closeTransferVariance({
    required String orderId,
    required String resolution,
    String? reason,
    String? evidencePath,
    String? idempotencyKey,
  }) async {
    closeCalls++;
    emit(const StartReceiveOrderLoading());
  }

  void completeClose() => emit(const StartReceiveOrderSuccess());
}

void main() {
  late _ControlledStartReceiveOrderCubit cubit;

  setUp(() async {
    await getIt.reset();
    cubit = _ControlledStartReceiveOrderCubit();
    getIt.registerFactory<StartReceiveOrderCubit>(() => cubit);
  });

  tearDown(() async {
    await getIt.reset();
    if (!cubit.isClosed) await cubit.close();
  });

  testWidgets(
    'open variance action is enabled, locks while saving, then refreshes actual state',
    (tester) async {
      final key = cubit.transferVarianceIntentKey(
        orderId: 'transfer-open',
        resolution: 'returned_to_sender',
        reason: 'confirmed return',
      );
      expect(
        cubit.transferVarianceIntentKey(
          orderId: 'transfer-open',
          resolution: 'returned_to_sender',
          reason: 'confirmed return',
        ),
        key,
      );
      expect(
        cubit.transferVarianceIntentKey(
          orderId: 'transfer-open',
          resolution: 'late_receipt',
          reason: 'confirmed return',
        ),
        isNot(key),
      );

      var refreshCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: NavigationService.I.navigatorKey,
          locale: const Locale('en'),
          supportedLocales: S.delegate.supportedLocales,
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(extensions: LightTheme.extension),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                AppResponsive.init(
                  context,
                  designWidth: 375,
                  designHeight: 812,
                );
                return BranchOrderTypeStrategy(
                  VarianceStatusStrategyImpl(),
                  orderId: 'transfer-open',
                  isInternalTransfer: true,
                  onTransferVarianceClosed: () => refreshCount++,
                ).buildButtons(context);
              },
            ),
          ),
        ),
      );

      final closeAction = find.text('Close Transfer Variance');
      expect(closeAction, findsOneWidget);
      final actionButton = tester.widget<ElevatedButton>(
        find.ancestor(of: closeAction, matching: find.byType(ElevatedButton)),
      );
      expect(actionButton.onPressed, isNotNull);

      await tester.tap(closeAction);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Closure'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(cubit.closeCalls, 1);
      expect(cubit.state, isA<StartReceiveOrderLoading>());
      expect(find.byType(AppButton), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      cubit.completeClose();
      await tester.pump();
      expect(refreshCount, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('supplier variance does not expose the transfer closure action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: NavigationService.I.navigatorKey,
        locale: const Locale('en'),
        supportedLocales: S.delegate.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(extensions: LightTheme.extension),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              AppResponsive.init(
                context,
                designWidth: 375,
                designHeight: 812,
              );
              return BranchOrderTypeStrategy(
                VarianceStatusStrategyImpl(),
                orderId: 'supplier-order',
              ).buildButtons(context);
            },
          ),
        ),
      ),
    );

    expect(find.text('Close Transfer Variance'), findsNothing);
  });
}
