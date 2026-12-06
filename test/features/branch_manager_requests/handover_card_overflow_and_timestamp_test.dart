import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/enums/shift_status/shift_handover_status.dart';
import 'package:assab/core/strategies/user_type_strategy.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/utils/api_result.dart';
import 'package:assab/core/utils/future_api_result.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/branch_manager_requests/data/models/handovers_response.dart';
import 'package:assab/features/branch_manager_requests/data/repository/requests_repository.dart';
import 'package:assab/features/branch_manager_requests/presentation/cubit/get_handovers/get_handovers_cubit.dart';
import 'package:assab/features/branch_manager_requests/presentation/screens/branch_manager_request_handovers_view.dart';
import 'package:assab/generated/l10n.dart';
import 'package:assab/shared/models/meta_model/meta_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRequestsRepository implements RequestsRepository {
  _FakeRequestsRepository(this.items);

  final List<HandoversResponseItem> items;

  @override
  FutureApiResult<HandoversResponse> getHandovers({required int page}) async {
    return ApiResult.success(
      HandoversResponse(
        data: items,
        meta: MetaModel(currentPage: 1, lastPage: 1, total: items.length),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildTestApp({
  required Locale locale,
  required List<HandoversResponseItem> items,
  UserType? actorRole,
}) {
  final cubit = GetHandoversCubit(_FakeRequestsRepository(items));
  final validationCubit = ValidationCubit(requiredFields: const {});

  return AppResponsiveBuilder(
    designWidth: 375,
    designHeight: 833,
    builder: (context) {
      return MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: Scaffold(
          body: MultiBlocProvider(
            providers: [
              BlocProvider<GetHandoversCubit>.value(value: cubit),
              BlocProvider<ValidationCubit>.value(value: validationCubit),
            ],
            child: BranchManagerRequestHandoversView(actorRole: actorRole),
          ),
        ),
      );
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testUuid = '01a23cf0-c8ed-7030-859b-c9a63c74a406';

  group('BranchManagerRequestHandoversView card layout & timestamp regression', () {
    testWidgets(
      'EN 320px width: no RenderFlex overflow, Receipt ID does not wrap vertically, UUID ellipsizes and copy works',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.binding.setSurfaceSize(const Size(320, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const item = HandoversResponseItem(
          id: 'shift-1',
          shiftDate: '2026-12-05',
          shiftDateIso: '2026-12-05T10:00:00Z',
          status: HandoverStatus.accepted,
          cashGiven: 1500,
          variance: '0.00',
          varianceAmount: 0,
          cashFrom: 'Ahmed Cashier',
          receiptId: testUuid,
          acceptanceMessage: null,
          responsibilityReviewedAt: '2026-12-05T14:30:00Z',
          canBeAccepted: false,
        );

        await tester.pumpWidget(
          _buildTestApp(locale: const Locale('en'), items: [item]),
        );
        await tester.pumpAndSettle();

        final receiptLabelFinder = find.text('Receipt ID');
        expect(receiptLabelFinder, findsOneWidget);
        final labelSize = tester.getSize(receiptLabelFinder);
        expect(
          labelSize.height,
          lessThan(30),
          reason: 'Receipt ID label should stay single-line and not wrap vertically',
        );

        final uuidTextWidget = tester.widget<Text>(find.text(testUuid));
        expect(uuidTextWidget.maxLines, 1);
        expect(uuidTextWidget.overflow, TextOverflow.ellipsis);

        final copyButton = find.byIcon(Icons.copy_rounded);
        expect(copyButton, findsOneWidget);
        await tester.tap(copyButton);
        await tester.pumpAndSettle();

        expect(copiedText, testUuid);
        expect(find.byType(SnackBar), findsOneWidget);
      },
    );

    testWidgets(
      'AR RTL 320px width: no RenderFlex overflow and Receipt ID label stays single-line',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const item = HandoversResponseItem(
          id: 'shift-2',
          shiftDate: '2026-12-05',
          shiftDateIso: '2026-12-05T10:00:00Z',
          status: HandoverStatus.accepted,
          cashGiven: 1500,
          variance: '0.00',
          varianceAmount: 0,
          cashFrom: 'أحمد الكاشير',
          receiptId: testUuid,
          acceptanceMessage: null,
          responsibilityReviewedAt: '2026-12-05T14:30:00Z',
          canBeAccepted: false,
        );

        await tester.pumpWidget(
          _buildTestApp(locale: const Locale('ar'), items: [item]),
        );
        await tester.pumpAndSettle();

        final arLabelFinder = find.text('رقم الإيصال');
        expect(arLabelFinder, findsOneWidget);
        expect(tester.getSize(arLabelFinder).height, lessThan(30));
      },
    );

    testWidgets(
      'Accepted handover displays formatted timestamp when accepted_at is present in JSON and handles null timestamp cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final withAcceptedAt = HandoversResponseItem.fromJson({
          'id': 'shift-3',
          'shift_date': '2026-12-05',
          'shift_date_iso': '2026-12-05T10:00:00Z',
          'status': 'accepted',
          'cash_given': 500,
          'variance': '0.00',
          'variance_amount': 0,
          'cash_from': 'Cashier One',
          'receipt_id': testUuid,
          'accepted_at': '2026-12-05T14:30:00Z',
          'responsibility_reviewed_at': null,
        });

        final withNullTimestamp = HandoversResponseItem.fromJson({
          'id': 'shift-4',
          'shift_date': '2026-12-05',
          'shift_date_iso': '2026-12-05T10:00:00Z',
          'status': 'accepted',
          'cash_given': 500,
          'variance': '0.00',
          'variance_amount': 0,
          'cash_from': 'Cashier Two',
          'responsibility_reviewed_at': null,
          'updated_at': '2026-12-06T01:00:00Z',
        });
        expect(withNullTimestamp.displayReviewedAt, isNull);

        await tester.pumpWidget(
          _buildTestApp(
            locale: const Locale('en'),
            items: [withAcceptedAt, withNullTimestamp],
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('You Accepted this handover on: Dec 5th, 2026'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Dec 6th, 2026'),
          findsNothing,
        );
        expect(
          find.text('You Accepted this handover'),
          findsOneWidget,
        );
        expect(
          find.text('You Accepted this handover on: '),
          findsNothing,
        );
      },
    );
  });
}
