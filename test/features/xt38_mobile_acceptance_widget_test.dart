import 'package:assab/core/errors/api_error_handler.dart';
import 'package:assab/core/errors/api_failure.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_error_production_screen.dart';
import 'package:assab/core/widgets/app_failure_widget.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/core/widgets/app_search_empty_result_widget.dart';
import 'package:assab/core/widgets/custom_paging_widget.dart';
import 'package:assab/features/shift_module_features/shift_management/data/model/shift/cash_shortage_allocation.dart';
import 'package:assab/features/shift_module_features/shift_management/data/model/shift/shortage_allocation_candidate.dart';
import 'package:assab/features/shift_module_features/shift_management/presentation/ui/widgets/end_shift_widgets/cash_shortage_allocation_widget.dart';
import 'package:assab/generated/l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildLocalizedApp({
  required Widget child,
  Locale locale = const Locale('ar'),
  Size designSize = const Size(375, 812),
}) {
  return AppResponsiveBuilder(
    designWidth: designSize.width,
    designHeight: designSize.height,
    builder: (_) => MaterialApp(
      locale: locale,
      supportedLocales: S.delegate.supportedLocales,
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  const sampleCandidates = [
    ShortageAllocationCandidate(
      id: '101',
      name: 'أحمد الكاشير',
      type: 'cashier',
      role: 'كاشير',
    ),
    ShortageAllocationCandidate(
      id: '202',
      name: 'خالد مدير الفرع',
      type: 'branch_manager',
      role: 'مدير فرع',
    ),
  ];

  group('XT-38 Mobile Acceptance: HTTP 500 Error & Empty States', () {
    testWidgets(
      'HTTP 500 DioException maps to ServerFailure and AppFailureWidget retries',
      (tester) async {
        final requestOptions = RequestOptions(path: '/api/v1/shifts/current');
        final dioError = DioException.badResponse(
          statusCode: 500,
          requestOptions: requestOptions,
          response: Response(
            requestOptions: requestOptions,
            statusCode: 500,
            data: {'message': 'Internal Server Error'},
          ),
        );

        final failure = ApiErrorHandler.handle(dioError, StackTrace.current);
        expect(failure, isA<ServerFailure>());
        expect(failure.statusCode, 500);

        var retried = false;
        await tester.pumpWidget(
          _buildLocalizedApp(
            child: AppFailureWidget(
              failure: failure,
              onRetry: () => retried = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Internal Server Error'), findsOneWidget);
        expect(
          find.byIcon(CupertinoIcons.antenna_radiowaves_left_right),
          findsOneWidget,
        );
        await tester.tap(find.byIcon(Icons.refresh));
        await tester.pump();
        expect(retried, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppErrorProductionScreen renders fallback error UI cleanly',
      (tester) async {
        await tester.pumpWidget(
          _buildLocalizedApp(
            locale: const Locale('en'),
            child: const AppErrorProductionScreen(
              message: 'HTTP 500: Service temporarily unavailable',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('HTTP 500: Service temporarily unavailable'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Empty state widgets render localized copy in AR and EN without overflow',
      (tester) async {
        for (final locale in const [Locale('ar'), Locale('en')]) {
          await tester.pumpWidget(
            _buildLocalizedApp(
              locale: locale,
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppSearchEmptyResultWidget(),
                  SizedBox(height: 12),
                  CustomPagingWidget(
                    condition: true,
                    text: 'No more items',
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          final context = tester.element(
            find.byType(AppSearchEmptyResultWidget),
          );
          expect(find.text(S.of(context).noSearchResultsFound), findsOneWidget);
          expect(find.text('No more items'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('XT-38 Mobile Acceptance: Draft Preservation', () {
    testWidgets(
      'Draft inputs and allocations survive lifecycle pause/resume, parent refresh, and back navigation',
      (tester) async {
        List<CashShortageAllocation> currentAllocations = const [
          CashShortageAllocation(
            responsibleType: 'cashier',
            responsibleId: '101',
            amount: 40.0,
          ),
        ];
        String? latestReason = 'عجز نهاية الوردية';
        var refreshCounter = 0;
        late StateSetter outerSetState;

        await tester.pumpWidget(
          _buildLocalizedApp(
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      Text('refresh:$refreshCounter'),
                      CashShortageAllocationWidget(
                        shortageAmount: 100.0,
                        candidates: sampleCandidates,
                        initialAllocations: currentAllocations,
                        initialReason: latestReason,
                        isReasonRequired: true,
                        onAllocationsChanged: (allocs) {
                          currentAllocations = allocs;
                        },
                        onReasonChanged: (reason) {
                          latestReason = reason;
                        },
                      ),
                      ElevatedButton(
                        key: const Key('push_secondary_route'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => Scaffold(
                                appBar: AppBar(title: const Text('Secondary')),
                                body: const Center(child: Text('Details')),
                              ),
                            ),
                          );
                        },
                        child: const Text('Open Details'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Update draft reason field.
        final reasonField = find.byType(TextField).last;
        await tester.enterText(reasonField, 'مسودة سبب العجز المحفوظة');
        await tester.pump();
        expect(latestReason, 'مسودة سبب العجز المحفوظة');

        // 1. Lifecycle pause -> resume (following Flutter's valid state machine)
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text('مسودة سبب العجز المحفوظة'), findsOneWidget);
        expect(currentAllocations.length, 1);

        // 2. Parent refresh (didUpdateWidget)
        outerSetState(() {
          refreshCounter++;
        });
        await tester.pumpAndSettle();
        expect(find.text('refresh:1'), findsOneWidget);
        expect(find.text('مسودة سبب العجز المحفوظة'), findsOneWidget);
        expect(currentAllocations.length, 1);

        // 3. Push secondary route and navigate back
        final pushBtn = find.byKey(const Key('push_secondary_route'));
        await tester.ensureVisible(pushBtn);
        await tester.pumpAndSettle();
        await tester.tap(pushBtn);
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);

        Navigator.of(
          tester.element(find.text('Details')),
        ).pop();
        await tester.pumpAndSettle();

        expect(find.text('مسودة سبب العجز المحفوظة'), findsOneWidget);
        expect(currentAllocations.length, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('XT-38 Mobile Acceptance: AR (RTL) & EN (LTR) across 3 widths', () {
    const viewports = <String, Size>{
      'mobile_360': Size(360, 800),
      'tablet_768': Size(768, 1024),
      'desktop_1280': Size(1280, 800),
    };
    const locales = <Locale>[Locale('ar'), Locale('en')];

    for (final locale in locales) {
      for (final entry in viewports.entries) {
        testWidgets(
          'renders error, empty, and form widgets without overflow (${locale.languageCode} @ ${entry.key})',
          (tester) async {
            tester.view.physicalSize = entry.value;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final failure = ApiErrorHandler.handle(
              DioException.badResponse(
                statusCode: 500,
                requestOptions: RequestOptions(path: '/api/v1/test'),
                response: Response(
                  requestOptions: RequestOptions(path: '/api/v1/test'),
                  statusCode: 500,
                  data: {'message': 'Server Error 500'},
                ),
              ),
              StackTrace.current,
            );

            await tester.pumpWidget(
              _buildLocalizedApp(
                locale: locale,
                designSize: entry.value,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppFailureWidget(failure: failure, onRetry: () {}),
                      const SizedBox(height: 12),
                      const AppSearchEmptyResultWidget(),
                      const SizedBox(height: 12),
                      CashShortageAllocationWidget(
                        shortageAmount: 150.0,
                        candidates: sampleCandidates,
                        initialAllocations: const [
                          CashShortageAllocation(
                            responsibleType: 'cashier',
                            responsibleId: '101',
                            amount: 50.0,
                          ),
                        ],
                        isReasonRequired: true,
                        onAllocationsChanged: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final ctx = tester.element(find.byType(AppFailureWidget));
            final expectedDirection = locale.languageCode == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr;
            expect(Directionality.of(ctx), expectedDirection);
            expect(find.text('Server Error 500'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
