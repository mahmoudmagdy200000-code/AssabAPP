import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/network/api_endpoints.dart';
import 'package:assab/features/receive_goods/presentation/screens/direct_purchase_decisions_screen.dart';
import 'package:assab/generated/l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Dio _mockDio(
  List<RequestOptions> requests, {
  required String role,
  Map<String, dynamic>? excessOverride,
  Map<String, dynamic>? priceOverride,
  Map<String, dynamic>? returnOverride,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'https://assab.test/api/v1/'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        requests.add(request);
        dynamic payload = <String, dynamic>{};
        if (request.path == 'purchase/direct-decisions') {
          final kind = request.queryParameters['kind'];
          payload = {
            'rows': [
              kind == 'returns'
                  ? {'id': 'return-1', 'number': 'RO-001'}
                  : {'id': 'receipt-1', 'number': 'GR-001'},
            ],
            'last_page': 1,
          };
        } else if (request.path == 'purchase/receiving/receipt-1/decisions/excess') {
          payload =
              excessOverride ??
              {
                'lines': {
                  'line-1': {
                    'variance_halalas': 5000,
                    'limit_halalas': 5000,
                    'required_roles': ['branch-manager', 'brand-owner'],
                  },
                },
                'context_hash': 'excess-ctx-1',
                'actor_roles': [role],
                'item_names': {'line-1': 'UAT Inv Flour'},
              };
        } else if (request.path == 'purchase/receiving/receipt-1/decisions/price') {
          payload =
              priceOverride ??
              {
                'lines': <Map<String, dynamic>>[],
                'actor_roles': [role],
                'item_names': <String, dynamic>{},
              };
        } else if (request.path == 'purchase/returns/return-1/refund-decision') {
          payload =
              returnOverride ??
              {
                'context_hash': 'ret-ctx-1',
                'actor_roles': [role],
                'document_ref': 'SUP-CN-901',
                'approved_source_ids': <String>[],
                'evidence_items': [
                  {
                    'purchase_order_item_id': 'po-item-1',
                    'name': 'UAT Inv Cups',
                  },
                ],
                'lines': {
                  'po-item-1': {
                    'variance_halalas': 6000,
                    'limit_halalas': 5000,
                    'required_roles': ['brand-owner'],
                  },
                },
              };
        }
        handler.resolve(
          Response(requestOptions: request, data: payload, statusCode: 200),
        );
      },
    ),
  );
  return dio;
}

void main() {
  tearDown(() => getIt.reset());

  testWidgets(
    'within-limit excess receipt allows branch-manager reject with mandatory reason',
    (tester) async {
      final requests = <RequestOptions>[];
      getIt.registerSingleton<Dio>(
        _mockDio(requests, role: 'branch-manager'),
      );

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [S.delegate],
          home: DirectPurchaseDecisionsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GR-001'));
      await tester.pumpAndSettle();

      expect(find.text('UAT Inv Flour'), findsOneWidget);
      expect(
        find.text('Difference 50.00 SAR · Limit 50.00 SAR'),
        findsOneWidget,
      );
      expect(requests.where((r) => r.method == 'POST'), isEmpty);

      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Confirm');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Damaged cartons');
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final post = requests.singleWhere((r) => r.method == 'POST');
      expect(post.path, 'purchase/receiving/receipt-1/decisions/excess/reject');
      expect(post.data, {
        'context_hash': 'excess-ctx-1',
        'receipt_item_ids': ['line-1'],
        'reason': 'Damaged cartons',
      });
    },
  );

  for (final role in ['branch-manager', 'brand-owner']) {
    testWidgets(
      'above-limit invoice price difference enforces assigned approver for $role',
      (tester) async {
        final requests = <RequestOptions>[];
        getIt.registerSingleton<Dio>(
          _mockDio(
            requests,
            role: role,
            excessOverride: {
              'lines': <String, dynamic>{},
              'invoice': {'number': 'INV-100'},
              'context_hash': 'excess-empty',
              'actor_roles': [role],
              'item_names': {'line-2': 'UAT Inv Oil'},
            },
            priceOverride: {
              'context_hash': 'price-ctx-1',
              'actor_roles': [role],
              'item_names': {'line-2': 'UAT Inv Oil'},
              'lines': [
                {
                  'receipt_item_id': 'line-2',
                  'price_approved': false,
                  'price_changed': true,
                  'invoice_unit_price': '55.01',
                  'assessment': {
                    'variance_halalas': 5001,
                    'limit_halalas': 5000,
                    'required_roles': ['brand-owner'],
                  },
                },
              ],
            },
          ),
        );

        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: [S.delegate],
            home: DirectPurchaseDecisionsScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('GR-001'));
        await tester.pumpAndSettle();

        expect(find.text('Invoice price difference'), findsOneWidget);
        expect(find.text('UAT Inv Oil'), findsOneWidget);
        expect(
          find.text('Difference 50.01 SAR · Limit 50.00 SAR'),
          findsOneWidget,
        );

        if (role == 'branch-manager') {
          expect(
            find.text('Waiting for the assigned approver.'),
            findsOneWidget,
          );
          expect(find.text('Approve'), findsNothing);
          expect(find.text('Reject'), findsNothing);
        } else {
          await tester.tap(find.text('Approve'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Owner approved price');
          await tester.pump();
          await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
          await tester.pumpAndSettle();
          final post = requests.singleWhere((r) => r.method == 'POST');
          expect(post.path, 'purchase/receiving/receipt-1/decisions/price/approve');
        }
      },
    );
  }

  for (final role in ['branch-manager', 'brand-owner']) {
    testWidgets(
      'returns refund decision tab isolates write actions by role for $role',
      (tester) async {
        final requests = <RequestOptions>[];
        getIt.registerSingleton<Dio>(_mockDio(requests, role: role));

        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: [S.delegate],
            home: DirectPurchaseDecisionsScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Returns'));
        await tester.pumpAndSettle();

        expect(find.text('RO-001'), findsOneWidget);
        await tester.tap(find.text('RO-001'));
        await tester.pumpAndSettle();

        expect(find.text('SUP-CN-901'), findsOneWidget);
        expect(find.text('UAT Inv Cups'), findsOneWidget);
        expect(
          find.text('Difference 60.00 SAR · Limit 50.00 SAR'),
          findsOneWidget,
        );
        expect(find.text('Reject'), findsNothing);
        if (role == 'branch-manager') {
          expect(find.text('Record supplier document'), findsOneWidget);
          expect(
            find.text('Waiting for the assigned approver.'),
            findsOneWidget,
          );
          expect(find.text('Approve'), findsNothing);
        } else {
          expect(find.text('Record supplier document'), findsNothing);
          expect(find.text('Approve'), findsOneWidget);
        }
      },
    );
  }

  group('ASSAB mobile workflow & role-namespace API contracts', () {
    test('shift, handover, variance, and workday contracts use scoped prefixes', () {
      expect(ApiEndpoint.cashierShifts, 'cashier/shifts');
      expect(ApiEndpoint.cashierMyShifts, 'cashier/my-shifts');
      expect(ApiEndpoint.cashierMyPendingShifts, 'cashier/my-shifts/pending');
      expect(ApiEndpoint.branchManagerShifts, 'branch-manager/shifts');
      expect(
        ApiEndpoint.branchManagerRequestsHandovers,
        'branch-manager/requests/handovers',
      );
      expect(
        ApiEndpoint.branchManagerRequestsVariances,
        'branch-manager/requests/variances',
      );
      expect(
        ApiEndpoint.startShiftHandover,
        'branch-manager/shifts/{shift}/start-handover',
      );
      expect(
        ApiEndpoint.shortageAllocationCandidates,
        'branch-manager/shifts/{shift}/shortage-allocation-candidates',
      );
      expect(ApiEndpoint.branchWorkDayMgmt, 'branch-manager/workday');
    });

    test('purchase, direct decision, receiving, inventory, waste, asset, and custody contracts match v3.5 routes', () {
      expect(ApiEndpoint.purchaseBranchItems, 'purchase/orders/branch-items');
      expect(
        ApiEndpoint.purchaseDirectSupplierItems,
        'purchase/orders/direct-supplier-items',
      );
      expect(
        ApiEndpoint.purchaseReceivingOrdersInProgress,
        'purchase/receiving/orders',
      );
      expect(
        ApiEndpoint.purchaseReceivingOrdersCompleted,
        'purchase/receiving/completed',
      );
      expect(ApiEndpoint.purchaseCreateReturns, 'purchase/returns');
      expect(ApiEndpoint.purchaseTransferItems, 'purchase/orders/transfer-items');
      expect(
        ApiEndpoint.inventoryWasteDamageReports,
        'inventory/waste-damage/reports',
      );
      expect(
        ApiEndpoint.inventoryWasteDamageProductsFromClosedOrders,
        'inventory/waste-damage/products-from-closed-orders',
      );
      expect(ApiEndpoint.inventoryMonthly, 'inventory/monthly');
      expect(ApiEndpoint.inventoryMonthlySubmit, 'inventory/monthly/{id}/submit');
      expect(
        ApiEndpoint.fixedAssetsReceiveAssets,
        'branch-manager/fixed-assets/receive-assets',
      );
      expect(
        ApiEndpoint.fixedAssetsReceiveAssetsConfirm,
        'branch-manager/fixed-assets/receive-assets/confirm',
      );
      expect(
        ApiEndpoint.fixedAssetsTransfersRequests,
        'branch-manager/fixed-assets/requests/transfers',
      );
      expect(
        ApiEndpoint.fixedAssetsHandoverStart,
        'branch-manager/fixed-assets/handover/start',
      );
      expect(
        ApiEndpoint.fixedAssetsHandoverSessionApproveAll,
        'branch-manager/fixed-assets/handover/sessions/{sessionId}/approve-all',
      );
      expect(ApiEndpoint.branchManagerExpenses, 'branch-manager/expenses');
      expect(
        ApiEndpoint.branchManagerExpensesCustodyBalance,
        'branch-manager/expenses/custody-balance',
      );
      expect(
        ApiEndpoint.custodyPersonalBalance,
        'branch-manager/ledger/personal-custody-balance',
      );
      expect(
        ApiEndpoint.custodyBranchBalance,
        'branch-manager/ledger/branch-custody-balance',
      );
    });

    test('role namespaces are isolated and legacy production hosts fail closed', () {
      expect(ApiEndpoint.cashierLogin.startsWith(ApiEndpoint.cashier), isTrue);
      expect(
        ApiEndpoint.branchManagerLogin.startsWith(ApiEndpoint.branchManager),
        isTrue,
      );
      expect(
        ApiEndpoint.brandOwnerLogin.startsWith(ApiEndpoint.brandOwner),
        isTrue,
      );
      expect(
        ApiEndpoint.branchManagerLogin.contains(ApiEndpoint.brandOwner),
        isFalse,
      );
      expect(
        () => ApiEndpoint.normalizeBaseUrl(
          'https://ivory-snail-183262.hostingersite.com',
          forbidLegacyProd: true,
        ),
        throwsStateError,
      );
      expect(
        ApiEndpoint.normalizeBaseUrl(
          'https://szkrjqiuo9s6d6nsy5fldc0j.62.72.19.141.sslip.io',
        ),
        'https://szkrjqiuo9s6d6nsy5fldc0j.62.72.19.141.sslip.io/api/v1/',
      );
    });
  });
}
