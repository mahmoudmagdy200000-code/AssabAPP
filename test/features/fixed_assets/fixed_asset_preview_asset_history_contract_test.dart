import 'package:flutter_test/flutter_test.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_asset_preview_asset_history_response.dart';

void main() {
  test(
    'parses persisted custody identity, reason, actor and receipt timestamp',
    () {
      final response = FixedAssetPreviewAssetHistoryResponse.fromJson({
        'data': {
          'assetId': 'asset-1',
          'assetName': 'Laptop',
          'assetCode': 'FA-1',
          'location': 'Cairo',
          'assetImage': '',
          'transfers': {
            'totalCount': 1,
            'transfers': [
              {
                'id': 'move-1',
                'date': '2026-11-29T12:00:00Z',
                'timestamp': '2026-11-29T12:00:00Z',
                'label': 'Transfer',
                'fromLocation': 'Branch A',
                'toLocation': 'Branch B',
                'fromEmployeeId': 'employee-a',
                'fromEmployeeName': 'A. Custodian',
                'toEmployeeId': 'employee-b',
                'toEmployeeName': 'B. Custodian',
                'reason': 'Relocation',
                'actorId': 'manager-b',
                'actorName': 'Branch Manager B',
              },
            ],
          },
        },
      });

      final movement = response.transfers!.transfers.single;
      expect(movement.fromEmployeeId, 'employee-a');
      expect(movement.fromEmployeeName, 'A. Custodian');
      expect(movement.toEmployeeId, 'employee-b');
      expect(movement.toEmployeeName, 'B. Custodian');
      expect(movement.reason, 'Relocation');
      expect(movement.actorId, 'manager-b');
      expect(movement.actorName, 'Branch Manager B');
      expect(movement.timestamp, '2026-11-29T12:00:00Z');
    },
  );

  test('keeps the earlier history response contract compatible', () {
    final response = FixedAssetPreviewAssetHistoryResponse.fromJson({
      'assetId': 'asset-legacy',
      'transfers': {
        'totalCount': 1,
        'transfers': [
          {'id': 'move-old', 'date': 'yesterday', 'label': 'Transfer'},
        ],
      },
    });

    final movement = response.transfers!.transfers.single;
    expect(movement.date, 'yesterday');
    expect(movement.fromEmployeeName, isEmpty);
    expect(movement.actorId, isNull);
  });
}
