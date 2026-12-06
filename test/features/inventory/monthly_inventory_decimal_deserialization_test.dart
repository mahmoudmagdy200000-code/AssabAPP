import 'package:assab/features/inventory/data/models/monthly_inventory_pending_product_payload.dart';
import 'package:assab/features/inventory/data/models/monthly_inventory_pending_products_response.dart';
import 'package:assab/features/inventory/data/models/monthly_inventory_details_response.dart';
import 'package:assab/features/inventory/data/models/update_qty_monthly_inventory_request.dart';
import 'package:assab/features/inventory/presentation/screens/monthly_inventory_details_view_details_screen.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/generated/l10n.dart';
import 'package:assab/shared/models/time_line_response.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'monthly pending inventory preserves a fractional quantity from JSON',
    () {
      final product = MonthlyInventoryPendingProduct.fromJson({
        'id': 'product-1',
        'item_id': 'item-1',
        'item_name': 'Olive oil',
        'unit': 'liter',
        'quantity_inventory': 1.75,
        'unit_price': 12.5,
        'category': 'Pantry',
        'subcategory': 'Oil',
        'preferred_count_method': 'manual',
      });

      expect(product.quantityInventory, 1.75);
    },
  );

  test('monthly pending inventory preserves integer and null quantities', () {
    final integerProduct = MonthlyInventoryPendingProduct.fromJson({
      ..._pendingProductJson,
      'quantity_inventory': 2,
    });
    final uncountedProduct = MonthlyInventoryPendingProduct.fromJson({
      ..._pendingProductJson,
      'quantity_inventory': null,
    });

    expect(integerProduct.quantityInventory, 2.0);
    expect(uncountedProduct.quantityInventory, isNull);
  });

  test(
    'realtime monthly inventory payload preserves fractional quantities',
    () {
      final payload = MonthlyInventoryPendingProductPayload.fromJson({
        'occurred_at': '2026-12-05T10:00:00Z',
        'payload': {
          'product': {
            'id': 'product-1',
            'item_id': 'item-1',
            'item_name': 'Olive oil',
            'unit': 'liter',
            'quantity_inventory': '1.75',
            'unit_price': '12.5',
            'category': 'Pantry',
            'subcategory': 'Oil',
          },
        },
      });

      expect(
        payload.toMonthlyInventoryPendingProduct().quantityInventory,
        1.75,
      );
    },
  );

  test('realtime monthly inventory payload preserves null quantity', () {
    final payload = MonthlyInventoryPendingProductPayload.fromJson({
      'occurred_at': '2026-12-05T10:00:00Z',
      'payload': {
        'product': {
          'id': 'product-1',
          'item_id': 'item-1',
          'item_name': 'Olive oil',
          'unit': 'liter',
          'quantity_inventory': null,
          'unit_price': '12.5',
          'category': 'Pantry',
          'subcategory': 'Oil',
        },
      },
    });

    expect(
      payload.toMonthlyInventoryPendingProduct().quantityInventory,
      isNull,
    );
  });

  test(
    'monthly quantity updates serialize fractional values without rounding',
    () {
      expect(UpdateQtyMonthlyInventoryRequest(quantity: 1.75).toJson(), {
        'quantity_inventory': 1.75,
      });
    },
  );

  testWidgets('monthly inventory details displays fractional quantity', (
    tester,
  ) async {
    final details = MonthlyInventoryDetailsData(
      id: 'inventory-1',
      inventoryNumber: 'MI-1',
      branch: MonthlyInventoryDetailsBranch(id: 'branch-1', name: 'Branch'),
      createdBy: MonthlyInventoryDetailsCreatedBy(id: 'user-1', name: 'User'),
      inventoryDate: '2026-12-05',
      startTime: '10:00',
      numberOfProducts: 1,
      expectedTimeMinutes: 10,
      status: 'completed',
      statusLabel: 'Completed',
      statusColor: '#000000',
      productsCount: 1,
      inventoriedCount: 1,
      staff: const [],
      products: [
        MonthlyInventoryDetailsProduct(
          id: 'product-1',
          itemId: 'item-1',
          itemName: 'Olive oil',
          itemLogo: null,
          unit: 'liter',
          quantityInventory: 1.75,
          unitPrice: 12.5,
          category: 'Pantry',
          subcategory: 'Oil',
          preferredCountMethod: 'manual',
        ),
      ],
      createdAt: '2026-12-05T10:00:00Z',
      updatedAt: '2026-12-05T10:00:00Z',
      timelines: const TimeLineResponse(timelines: []),
    );

    await tester.pumpWidget(
      AppResponsiveBuilder(
        builder: (_) => MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.delegate.supportedLocales,
          home: Scaffold(
            body: MonthlyInventoryDetailsViewDetailsScreen(details: details),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1.75 liter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

const _pendingProductJson = {
  'id': 'product-1',
  'item_id': 'item-1',
  'item_name': 'Olive oil',
  'unit': 'liter',
  'unit_price': 12.5,
  'category': 'Pantry',
  'subcategory': 'Oil',
  'preferred_count_method': 'manual',
};
