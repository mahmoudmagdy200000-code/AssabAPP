class UpdateQtyMonthlyInventoryRequest {
  final double quantity;

  UpdateQtyMonthlyInventoryRequest({required this.quantity});

  Map<String, dynamic> toJson() => {'quantity_inventory': quantity};
}
