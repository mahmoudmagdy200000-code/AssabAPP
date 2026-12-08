import 'package:assab/core/cubits/paging_cubit/paging_cubit.dart';
import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/enums/custody_requests_status_enum.dart';
import 'package:assab/core/responsive/app_responsive.dart';
import 'package:assab/core/strategies/user_type_strategy.dart';
import 'package:assab/core/theme/light_theme.dart';
import 'package:assab/features/custody/data/data_sources/custody_remote_data_source.dart';
import 'package:assab/features/custody/data/models/custody_request_details_response.dart';
import 'package:assab/features/custody/data/repository/custody_repository.dart';
import 'package:assab/features/custody/presentation/cubit/get_custody_details/get_custody_details_cubit.dart';
import 'package:assab/features/custody/presentation/cubit/get_custody_details/get_custody_details_state.dart';
import 'package:assab/features/custody/presentation/cubit/get_branch_balance/get_branch_balance_cubit.dart';
import 'package:assab/features/custody/presentation/screens/custody_request_details_screen.dart';
import 'package:assab/generated/l10n.dart';
import 'package:assab/shared/models/time_line_response.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _UnusedCustodyRemoteDataSource implements CustodyRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _baseUrl = 'https://example.test/api/v1/';
final _receiptPreferenceKey =
    'custody_receipt_v2:${Uri.encodeComponent(_baseUrl)}:manager-1:request-1';

class _UnusedCustodyRepository extends CustodyRepository {
  _UnusedCustodyRepository() : super(_UnusedCustodyRemoteDataSource());
}

class _TestGetCustodyDetailsCubit extends GetCustodyDetailsCubit {
  _TestGetCustodyDetailsCubit(this._details)
    : super(_UnusedCustodyRepository());

  final CustodyRequestDetailsData _details;

  @override
  Future<void> getRequestDetails({required String requestId}) async {
    emit(
      GetCustodyRequestDetailsSuccess(
        CustodyRequestDetailsResponse(data: _details),
      ),
    );
  }
}

class _FailingGetBranchBalanceCubit extends GetBranchBalanceCubit {
  _FailingGetBranchBalanceCubit() : super(_UnusedCustodyRepository());

  @override
  Future<void> getBranchBalance() async {
    throw StateError('Test refresh failure');
  }
}

CustodyRequestDetailsData _details({
  CustodyRequestsStatusEnum status = CustodyRequestsStatusEnum.approved,
  bool canConfirmReceipt = true,
  bool canResubmit = false,
}) => CustodyRequestDetailsData(
  requestId: 'request-1',
  status: status,
  details: CustodyRequestDetailsInfo(
    requestedAmount: 250,
    purpose: 'Branch float',
    preferredReceiptMethod: 'Cash',
    attachments: const [],
    additionalNotes: null,
  ),
  timeline: const TimeLineResponse(timelines: []),
  approval: null,
  rejection: null,
  canConfirmReceipt: canConfirmReceipt,
  canResubmit: canResubmit,
);

Future<void> _pumpReceiptScreen(
  WidgetTester tester, {
  required Locale locale,
  CustodyRequestsStatusEnum status = CustodyRequestsStatusEnum.approved,
  bool canConfirmReceipt = true,
  bool canResubmit = false,
  bool hasPendingReceipt = false,
}) async {
  SharedPreferences.setMockInitialValues({
    'u_id': 'manager-1',
    if (hasPendingReceipt) _receiptPreferenceKey: true,
  });
  final details = _details(
    status: status,
    canConfirmReceipt: canConfirmReceipt,
    canResubmit: canResubmit,
  );
  getIt.registerFactory<GetCustodyDetailsCubit>(
    () => _TestGetCustodyDetailsCubit(details),
  );
  getIt.registerSingleton<Dio>(
    Dio(BaseOptions(baseUrl: _baseUrl))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) =>
              handler.reject(DioException(requestOptions: options)),
        ),
      ),
  );

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: ThemeData(extensions: LightTheme.extension),
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.delegate.supportedLocales,
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => PagingCubit(totalSteps: 3)),
          BlocProvider<GetBranchBalanceCubit>(
            create: (_) => _FailingGetBranchBalanceCubit(),
          ),
        ],
        child: Builder(
          builder: (context) {
            AppResponsive.init(context, designWidth: 390, designHeight: 844);
            return CustodyRequestDetailsScreen(
              requestId: 'request-1',
              userTypeStrategy: BranchManagerUserStrategy(),
            );
          },
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('English receipt and approval text use English labels', (
    tester,
  ) async {
    await _pumpReceiptScreen(tester, locale: const Locale('en'));

    expect(find.text('Confirm cash receipt'), findsOneWidget);
    expect(find.text('تأكيد استلام التغذية'), findsNothing);
    expect(find.text('تم الاستلام'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Confirm cash receipt'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Confirm cash receipt')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('Did you actually receive the amount?'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Cancel')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Confirm Receipt')),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approval'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Your custody request requires approval from one of the following individuals. Only one approval is needed to proceed.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Arabic receipt and approval text use Arabic labels', (
    tester,
  ) async {
    await _pumpReceiptScreen(tester, locale: const Locale('ar'));

    expect(find.text('تأكيد استلام التغذية'), findsOneWidget);
    await tester.tap(find.text('تأكيد استلام التغذية'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('تأكيد استلام التغذية')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('هل استلمت المبلغ فعلياً؟'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('إلغاء')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('تأكيد الاستلام')),
      findsOneWidget,
    );
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موافقة'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'يتطلب طلب العهدة موافقة أحد الأشخاص التاليين. تكفي موافقة واحدة للمتابعة.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('English pending receipt and resubmission states are localized', (
    tester,
  ) async {
    await _pumpReceiptScreen(
      tester,
      locale: const Locale('en'),
      status: CustodyRequestsStatusEnum.rejected,
      canConfirmReceipt: false,
      canResubmit: true,
      hasPendingReceipt: true,
    );

    expect(
      find.text(
        'Receipt is pending. Refresh the status, and contact the accountant or system administrator if it remains uncertain.',
      ),
      findsOneWidget,
    );
    expect(find.text('Refresh receipt status'), findsOneWidget);
    expect(find.text('Submit Request'), findsOneWidget);
    expect(find.textContaining('الاستلام معلّق'), findsNothing);

    await tester.tap(find.text('Refresh receipt status'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text(
        'Could not refresh the status. Contact the accountant or system administrator.',
      ),
      findsOneWidget,
    );

    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold)),
    ).hideCurrentSnackBar();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Submit Request'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text(
        'Resubmission is not confirmed. Refresh the status before trying again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Arabic pending receipt and resubmission states are localized', (
    tester,
  ) async {
    await _pumpReceiptScreen(
      tester,
      locale: const Locale('ar'),
      status: CustodyRequestsStatusEnum.rejected,
      canConfirmReceipt: false,
      canResubmit: true,
      hasPendingReceipt: true,
    );

    expect(
      find.text(
        'الاستلام معلّق. حدّث الحالة، وإن بقيت غير مؤكدة تواصل مع المحاسب أو مسؤول النظام.',
      ),
      findsOneWidget,
    );
    expect(find.text('تحديث حالة الاستلام'), findsOneWidget);
    expect(find.text('إرسال الطلب'), findsOneWidget);

    await tester.tap(find.text('تحديث حالة الاستلام'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text('تعذر تحديث الحالة. تواصل مع المحاسب أو مسؤول النظام.'),
      findsOneWidget,
    );

    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold)),
    ).hideCurrentSnackBar();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('إرسال الطلب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text('لم تتأكد إعادة الإرسال. حدّث الحالة قبل المحاولة مرة أخرى.'),
      findsOneWidget,
    );
  });

  testWidgets('completed custody request status is localized in English', (
    tester,
  ) async {
    await _pumpReceiptScreen(
      tester,
      locale: const Locale('en'),
      status: CustodyRequestsStatusEnum.completed,
      canConfirmReceipt: false,
    );

    expect(find.text('Received'), findsOneWidget);
    expect(find.text('تم الاستلام'), findsNothing);
  });

  testWidgets('completed custody request status is localized in Arabic', (
    tester,
  ) async {
    await _pumpReceiptScreen(
      tester,
      locale: const Locale('ar'),
      status: CustodyRequestsStatusEnum.completed,
      canConfirmReceipt: false,
    );

    expect(find.text('تم الاستلام'), findsOneWidget);
  });
}
