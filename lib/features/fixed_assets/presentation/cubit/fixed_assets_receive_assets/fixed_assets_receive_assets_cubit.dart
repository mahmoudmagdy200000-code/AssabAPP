import 'package:assab/core/errors/api_error_model.dart';
import 'package:assab/core/errors/api_failure.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/helpers/safe_cubit.dart';
import '../../../data/models/receive_assets_batch_result.dart';
import '../../../data/models/receive_assets_request.dart';
import '../../../data/repositories/fixed_assets_repository.dart';

part 'fixed_assets_receive_assets_state.dart';

@injectable
class FixedAssetsReceiveAssetsCubit
    extends SafeCubit<FixedAssetsReceiveAssetsState> {
  final FixedAssetsRepository _repository;

  ReceiveAssetsBatchResult? _lastBatchResult;
  final Set<String> _succeededAssetIds = <String>{};
  final Map<String, ReceiveAssetsFailedItem> _failedByAssetId =
      <String, ReceiveAssetsFailedItem>{};

  ReceiveAssetsBatchResult? get lastBatchResult => _lastBatchResult;
  Set<String> get succeededAssetIds => Set.unmodifiable(_succeededAssetIds);
  Map<String, ReceiveAssetsFailedItem> get failedByAssetId =>
      Map.unmodifiable(_failedByAssetId);

  FixedAssetsReceiveAssetsCubit(this._repository)
    : super(FixedAssetsReceiveAssetsInitial());

  Future<void> receiveAssets({required ReceiveAssetsRequest request}) async {
    if (state is FixedAssetsReceiveAssetsLoading) return;

    emit(FixedAssetsReceiveAssetsLoading());

    final result = await _repository.receiveAssets(request: request);

    handle(
      result,
      success: (batch) {
        if (batch.received.isEmpty && batch.failed.isEmpty) {
          emit(
            FixedAssetsReceiveAssetsFailure(
              failure: UnknownFailure(
                error: DioErrorModel(
                  message: 'Empty or malformed receive response from server.',
                ),
                icon: Icons.error_outline,
                statusCode: 500,
                stackTrace: StackTrace.current,
              ),
            ),
          );
          return;
        }

        _lastBatchResult = batch;
        for (final ok in batch.received) {
          _succeededAssetIds.add(ok.assetId);
          _failedByAssetId.remove(ok.assetId);
        }
        for (final fail in batch.failed) {
          _failedByAssetId[fail.assetId] = fail;
        }

        if (batch.isPartial) {
          emit(FixedAssetsReceiveAssetsPartial(result: batch));
        } else if (batch.isAllFailed) {
          emit(FixedAssetsReceiveAssetsAllFailed(result: batch));
        } else {
          emit(FixedAssetsReceiveAssetsSuccess(result: batch));
        }
      },
      failure: (failure) =>
          emit(FixedAssetsReceiveAssetsFailure(failure: failure)),
    );
  }
}
