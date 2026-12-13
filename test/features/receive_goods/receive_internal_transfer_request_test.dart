import 'package:assab/features/receive_goods/data/models/receive_internal_transfer_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'internal transfer request sends explicit PO line IDs and preserves zero',
    () {
      const request = ReceiveInternalTransferRequest(
        idempotencyKey: 'g01-receipt-key',
        items: [
          ReceiveInternalTransferItem(
            purchaseOrderItemId: 'line-1',
            quantityReceived: 0,
          ),
          ReceiveInternalTransferItem(
            purchaseOrderItemId: 'line-2',
            quantityReceived: 7.125,
          ),
        ],
      );

      expect(request.toJson(), {
        'items': [
          {'purchase_order_item_id': 'line-1', 'quantity_received': 0},
          {'purchase_order_item_id': 'line-2', 'quantity_received': 7.125},
        ],
        'idempotency_key': 'g01-receipt-key',
      });
    },
  );

  test('omits only an absent idempotency key', () {
    const request = ReceiveInternalTransferRequest(
      items: [
        ReceiveInternalTransferItem(
          purchaseOrderItemId: 'line-1',
          quantityReceived: 0,
        ),
      ],
    );

    expect(request.toJson(), {
      'items': [
        {'purchase_order_item_id': 'line-1', 'quantity_received': 0},
      ],
    });
  });
}
