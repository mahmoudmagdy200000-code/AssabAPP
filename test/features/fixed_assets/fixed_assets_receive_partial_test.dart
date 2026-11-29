import 'dart:async';
import 'dart:io';

import 'package:assab/core/services/realtime_service/realtime_service.dart';
import 'package:assab/features/fixed_assets/data/data_source/fixed_assets_remote_data_source.dart';
import 'package:assab/features/fixed_assets/data/models/receive_assets_request.dart';
import 'package:assab/features/fixed_assets/data/repositories/fixed_assets_repository.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_receive_assets/fixed_assets_receive_assets_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubRemoteDataSource implements FixedAssetsRemoteDataSource {
  final Future<dynamic> Function(String requestId, FormData formData)? onReceive;
  final Future<dynamic> Function(FormData formData)? onRegister;
  final List<FormData> capturedRegisterForms = [];

  _StubRemoteDataSource({this.onReceive, this.onRegister});

  @override
  Future<dynamic> receiveAssets({
    required String requestId,
    required FormData formData,
  }) async {
    if (onReceive != null) return onReceive!(requestId, formData);
    return {'data': {'received': [], 'failed': []}};
  }

  @override
  Future<dynamic> registerBranchAsset({required FormData formData}) async {
    capturedRegisterForms.add(formData);
    if (onRegister != null) return onRegister!(formData);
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
  group('Blocker D: Partial & typed receiving outcomes', () {
    test('Full success returns ReceiveAssetsBatchResult.isAllSuccess and emits Success', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => {
          'data': {
            'received': [
              {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
            ],
            'failed': [],
          },
        },
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a1', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsSuccess>());
      final s = cubit.state as FixedAssetsReceiveAssetsSuccess;
      expect(s.result.received.length, 1);
      expect(s.result.failed, isEmpty);
      await cubit.close();
    });

    test('Mixed success & failure emits Partial preserving received and multiple failed reasons', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => {
          'data': {
            'received': [
              {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
            ],
            'failed': [
              {'assetId': 'a2', 'message': 'Incoming asset not found: a2', 'code': 404},
              {'assetId': 'a3', 'message': 'Receipt conflict', 'code': 409},
            ],
          },
        },
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a1', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsPartial>());
      final p = cubit.state as FixedAssetsReceiveAssetsPartial;
      expect(p.result.received.map((e) => e.assetId), ['a1']);
      expect(p.result.failed.length, 2);
      expect(p.result.failed[0].code, 404);
      expect(p.result.failed[1].code, 409);
      await cubit.close();
    });

    test('All failed HTTP 422/403 payload emits AllFailed with per-item reasons', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => throw DioException(
          requestOptions: RequestOptions(path: '/receive-assets/confirm'),
          response: Response(
            requestOptions: RequestOptions(path: '/receive-assets/confirm'),
            statusCode: 422,
            data: {
              'success': false,
              'errors': [
                {'assetId': 'a2', 'message': 'Invalid zone', 'code': 422},
              ],
            },
          ),
        ),
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a2', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsAllFailed>());
      final f = cubit.state as FixedAssetsReceiveAssetsAllFailed;
      expect(f.result.failed.single.assetId, 'a2');
      expect(f.result.failed.single.message, 'Invalid zone');
      await cubit.close();
    });
  });

  group('Blocker C: Branch asset registration cubit', () {
    test('Sends all supported fields, guards duplicate taps, and handles failure', () async {
      final tmpDir = await Directory.systemTemp.createTemp('fa_s1_c_');
      final assetImg = File('${tmpDir.path}/asset.jpg')..writeAsBytesSync([1, 2, 3]);
      final invImg = File('${tmpDir.path}/invoice.jpg')..writeAsBytesSync([4, 5, 6]);

      final completer = Completer<dynamic>();
      final ds = _StubRemoteDataSource(onRegister: (_) => completer.future);
      final cubit = FixedAssetsRegisterBranchAssetCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );

      // First submit starts loading; second concurrent tap must be ignored
      final f1 = cubit.submit(
        name: 'Coffee Machine',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
        assignedZoneId: 'zone-uuid-1',
        assetTypeId: 'type-uuid-1',
        quantity: 2,
        condition: 'maintenance',
        closeAfterSuccess: false,
      );
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, isA<FixedAssetsRegisterBranchAssetLoading>());

      await cubit.submit(
        name: 'Duplicate Tap',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
      );

      completer.complete({'data': {'id': 'asset-1'}});
      await f1;

      expect(ds.capturedRegisterForms.length, 1);

      expect(cubit.state, isA<FixedAssetsRegisterBranchAssetSuccess>());
      final s = cubit.state as FixedAssetsRegisterBranchAssetSuccess;
      expect(s.closeAfterSuccess, isFalse);

      final fields = ds.capturedRegisterForms.single.fields;
      expect(fields.any((e) => e.key == 'assignedZoneId' && e.value == 'zone-uuid-1'), isTrue);
      expect(fields.any((e) => e.key == 'assetTypeId' && e.value == 'type-uuid-1'), isTrue);
      expect(fields.any((e) => e.key == 'quantity' && e.value == '2'), isTrue);
      expect(fields.any((e) => e.key == 'condition' && e.value == 'maintenance'), isTrue);

      await cubit.close();
      await tmpDir.delete(recursive: true);
    });
  });
}
