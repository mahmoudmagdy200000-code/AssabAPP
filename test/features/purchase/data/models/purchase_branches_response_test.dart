import 'package:flutter_test/flutter_test.dart';
import 'package:assab/features/purchase/data/models/purchase_branches_response.dart';

Map<String, dynamic> _branchJson(Object? lastUpdate) => {
  'branch_id': '2',
  'branch': {'id': '2', 'name': 'Branch 2', 'location': null, 'image': null},
  'branch_manager': {'id': '7', 'name': 'Manager', 'image': null},
  'item_id': '9',
  'item_title': 'Item',
  'item_logo': null,
  'quantity': 10,
  'total_amount': 20,
  'available_quantity': 12,
  'available_quantity_label': '12 kg',
  'availability_percentage': 100,
  'quality': null,
  'expiry_date': null,
  'cooling_status': false,
  'last_update': lastUpdate,
  'distance': {'distance_km': 1, 'estimated_hours': 1},
  'response_rate': 100,
  'rating': 5,
};

void main() {
  group('PurchaseBranchData last_update', () {
    test('accepts a missing timestamp as unavailable', () {
      final branch = PurchaseBranchData.fromJson(_branchJson(null));

      expect(branch.lastUpdate, isNull);
      expect(branch.availableQuantity, 12);
      expect(branch.toJson()['last_update'], isNull);
    });

    test('preserves a valid timestamp', () {
      final branch = PurchaseBranchData.fromJson(
        _branchJson('2026-12-12 10:30:00'),
      );

      expect(branch.lastUpdate, '2026-12-12 10:30:00');
    });
  });
}
