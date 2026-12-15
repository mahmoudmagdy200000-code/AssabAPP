import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/generated/l10n.dart';
import 'package:assab/features/receive_goods/presentation/screens/direct_purchase_decisions_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => getIt.reset());

  for (final role in ['branch-manager', 'brand-owner']) {
    testWidgets(
      'direct purchase excess review respects the server role for $role',
      (tester) async {
        final requests = <RequestOptions>[];
        final dio = Dio(BaseOptions(baseUrl: 'https://assab.test/api/v1/'));
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              requests.add(request);
              final payload = switch (request.path) {
                'purchase/direct-decisions' => {
                  'rows': [
                    {'id': 'receipt-1', 'number': 'GR-001'},
                  ],
                  'last_page': 1,
                },
                'purchase/receiving/receipt-1/decisions/excess' => {
                  'lines': {
                    'line-1': {
                      'variance_halalas': 5001,
                      'limit_halalas': 5000,
                      'required_roles': ['brand-owner', 'brand-manager'],
                    },
                  },
                  'context_hash': 'current-document',
                  'actor_roles': [role],
                  'item_names': {'line-1': 'Flour'},
                },
                _ => <String, dynamic>{},
              };
              handler.resolve(
                Response(
                  requestOptions: request,
                  data: payload,
                  statusCode: 200,
                ),
              );
            },
          ),
        );
        getIt.registerSingleton<Dio>(dio);

        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: [S.delegate],
            home: DirectPurchaseDecisionsScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('GR-001'));
        await tester.pumpAndSettle();
        expect(find.text('Flour'), findsOneWidget);
        expect(
          find.text('Difference 50.01 SAR · Limit 50.00 SAR'),
          findsOneWidget,
        );

        // Viewing a variance must never acknowledge it.
        expect(requests.where((r) => r.method == 'POST'), isEmpty);
        if (role == 'branch-manager') {
          expect(
            find.text('Waiting for the assigned approver.'),
            findsOneWidget,
          );
          expect(find.text('Approve'), findsNothing);
        } else {
          await tester.tap(find.text('Approve'));
          await tester.pumpAndSettle();
          final confirm = find.widgetWithText(FilledButton, 'Confirm');
          expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
          await tester.enterText(find.byType(TextField), '   ');
          await tester.pump();
          expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
          await tester.tap(find.text(S.current.back));
          await tester.pumpAndSettle();
          expect(requests.where((r) => r.method == 'POST'), isEmpty);
          await tester.tap(find.text('Approve'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byType(TextField),
            'Checked supplier delivery',
          );
          await tester.pump();
          await tester.tap(find.text('Confirm'));
          await tester.pumpAndSettle();
          final decision = requests.singleWhere(
            (request) => request.method == 'POST',
          );
          expect(
            decision.path,
            'purchase/receiving/receipt-1/decisions/excess/approve',
          );
          expect(decision.data, {
            'context_hash': 'current-document',
            'receipt_item_ids': ['line-1'],
            'reason': 'Checked supplier delivery',
          });
        }
      },
    );
  }
}
