import 'dart:io';

import 'package:assab/features/fixed_assets/data/data_source/fixed_assets_remote_data_source.dart';
import 'package:assab/features/fixed_assets/data/models/receive_assets_request.dart';
import 'package:assab/features/fixed_assets/data/repositories/fixed_assets_repository.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:assab/core/services/realtime_service/realtime_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubRemoteDataSource implements FixedAssetsRemoteDataSource {
  final dynamic receiveResponse;
  FormData? capturedRegisterFormData;
  _StubRemoteDataSource(this.receiveResponse);

  @override
  Future<dynamic> receiveAssets({
    required String requestId,
    required FormData formData,
  }) async => receiveResponse;

  @override
  Future<dynamic> registerBranchAsset({
    required FormData formData,
  }) async {
    capturedRegisterFormData = formData;
    return {'data': {'id': 'asset-uuid-1', 'status': 'pending_accountant'}};
  }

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

  test('AUD-FA-S1-03: FixedAssetsRegisterBranchAssetCubit submits multipart FormData', () async {
    final tmpDir = await Directory.systemTemp.createTemp('fa_s1_test_');
    final assetImg = File('${tmpDir.path}/asset.jpg')..writeAsBytesSync([1, 2, 3]);
    final invImg = File('${tmpDir.path}/invoice.jpg')..writeAsBytesSync([4, 5, 6]);

    final ds = _StubRemoteDataSource({});
    final repo = FixedAssetsRepository(ds, _StubRealtimeService());
    final cubit = FixedAssetsRegisterBranchAssetCubit(repo);

    await cubit.submit(
      name: 'Coffee Machine',
      category: 'kitchen',
      assetImagePath: assetImg.path,
      invoiceImagePath: invImg.path,
    );

    expect(cubit.state, isA<FixedAssetsRegisterBranchAssetSuccess>());
    expect(ds.capturedRegisterFormData, isNotNull);
    expect(
      ds.capturedRegisterFormData!.fields.any((e) => e.key == 'name' && e.value == 'Coffee Machine'),
      isTrue,
    );
    expect(ds.capturedRegisterFormData!.files.length, 2);

    await cubit.close();
    await tmpDir.delete(recursive: true);
  });
}
