class ReceiveInternalTransferItem {
  final String purchaseOrderItemId;
  final num quantityReceived;

  const ReceiveInternalTransferItem({
    required this.purchaseOrderItemId,
    required this.quantityReceived,
  });

  Map<String, dynamic> toJson() => {
    'purchase_order_item_id': purchaseOrderItemId,
    'quantity_received': quantityReceived,
  };
}

class ReceiveInternalTransferRequest {
  final List<ReceiveInternalTransferItem> items;
  final String? idempotencyKey;

  const ReceiveInternalTransferRequest({
    required this.items,
    this.idempotencyKey,
  });

  Map<String, dynamic> toJson() => {
    'items': items.map((item) => item.toJson()).toList(),
    if (idempotencyKey != null && idempotencyKey!.isNotEmpty)
      'idempotency_key': idempotencyKey,
  };
}
