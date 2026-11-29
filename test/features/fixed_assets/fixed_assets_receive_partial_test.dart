import 'package:assab/features/fixed_assets/data/data_source/fixed_assets_remote_data_source.dart';
import 'package:assab/features/fixed_assets/data/models/receive_assets_request.dart';
import 'package:assab/features/fixed_assets/data/repositories/fixed_assets_repository.dart';
import 'package:assab/core/services/realtime_service/realtime_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubRemoteDataSource implements FixedAssetsRemoteDataSource {
  final dynamic receiveResponse;
  _StubRemoteDataSource(this.receiveResponse);

  @override
  Future<dynamic> receiveAssets({
    required String requestId,
    required FormData formData,
  }) async => receiveResponse;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubRealtimeService implements RealtimeService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('receiveAssets does not treat partial batch failure as full success', () async {
    final repo = FixedAssetsRepository(
      _StubRemoteDataSource({
        'data': {
          'received': [
            {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
          ],
          'failed': [
            {'assetId': 'a2', 'message': 'Incoming asset not found: a2'},
          ],
        },
      }),
      _StubRealtimeService(),
    );

    final req = ReceiveAssetsRequest(
      requestId: 'a1',
      type: 'from_finance',
      items: [],
    );

    final result = await repo.receiveAssets(request: req);
    final failed = result.when(failure: (_) => true, success: (_) => false);
    expect(failed, isTrue);
  });

  test('receiveAssets succeeds when failed array is empty', () async {
    final repo = FixedAssetsRepository(
      _StubRemoteDataSource({
        'data': {
          'received': [
            {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
          ],
          'failed': [],
        },
      }),
      _StubRealtimeService(),
    );

    final req = ReceiveAssetsRequest(
      requestId: 'a1',
      type: 'from_finance',
      items: [],
    );

    final result = await repo.receiveAssets(request: req);
    final succeeded = result.when(failure: (_) => false, success: (_) => true);
    expect(succeeded, isTrue);
  });
}
