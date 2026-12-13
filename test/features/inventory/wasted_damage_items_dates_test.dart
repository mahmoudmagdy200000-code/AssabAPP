import 'package:assab/features/inventory/data/models/wasted_damage_items_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog and missing or malformed dates deserialize as unavailable', () {
    final row = <String, dynamic>{
      'id': 'item-1',
      'purchase_order_item_id': '',
      'purchase_order_id': '',
      'order_number': '',
      'item_id': 'item-1',
      'item_name': 'Synthetic catalog item',
      'item_code': 'SYN-1',
      'item_logo': null,
      'item_unit': 'piece',
      'category': 'Synthetic',
      'subcategory': 'Test',
      'quantity_ordered': '0.000',
      'quantity_received': '0.000',
      'unit_price': '0.00',
      'closed_at': '',
      'available_in_stock': 0,
      'price_per_unit': 0,
      'expiration_date': 'not-a-date',
      'storage_location': '',
    };

    for (final unavailableDate in <dynamic>[null, '', 'not-a-date']) {
      final item = WastedDamageItemData.fromJson({
        ...row,
        'closed_at': unavailableDate,
        'expiration_date': unavailableDate,
      });

      expect(item.closedAt, isNull);
      expect(item.expirationDate, isNull);
    }
  });

  test('valid ISO dates remain available', () {
    final row = <String, dynamic>{
      'id': 'order-item-1',
      'purchase_order_item_id': 'order-item-1',
      'purchase_order_id': 'order-1',
      'order_number': 'PO-1',
      'item_id': 'item-1',
      'item_name': 'Synthetic ordered item',
      'item_code': 'SYN-1',
      'item_logo': null,
      'item_unit': 'piece',
      'category': 'Synthetic',
      'subcategory': 'Test',
      'quantity_ordered': '1.000',
      'quantity_received': '1.000',
      'unit_price': '2.00',
      'closed_at': '2026-10-02T00:00:00.000000Z',
      'available_in_stock': 1,
      'price_per_unit': 2,
      'expiration_date': '2027-03-04',
      'storage_location': '',
    };

    final item = WastedDamageItemData.fromJson(row);

    expect(item.closedAt, DateTime.utc(2026, 10, 2));
    expect(item.expirationDate, DateTime(2027, 3, 4));
  });
}
