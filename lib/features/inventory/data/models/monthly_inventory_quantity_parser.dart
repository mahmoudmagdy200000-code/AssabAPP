double? parseMonthlyInventoryQuantity(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) {
    final parsed = double.tryParse(value);
    if (parsed != null) return parsed;
  }

  throw FormatException('Invalid monthly inventory quantity: $value');
}
