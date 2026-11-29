import 'package:assab/core/errors/api_failure.dart';
import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/helpers/safe_cubit.dart';
import '../../../data/repositories/fixed_assets_repository.dart';

part 'fixed_assets_register_branch_asset_state.dart';

class FixedAssetsRegisterBranchAssetCubit
    extends SafeCubit<FixedAssetsRegisterBranchAssetState> {
  final FixedAssetsRepository _repository;

  FixedAssetsRegisterBranchAssetCubit(this._repository)
    : super(FixedAssetsRegisterBranchAssetInitial());

  Future<void> submit({
    required String name,
    required String category,
    required String assetImagePath,
    required String invoiceImagePath,
    String? invNum,
    String? serial,
    int? costHalalas,
    String? notes,
    bool closeAfterSuccess = true,
  }) async {
    emit(FixedAssetsRegisterBranchAssetLoading());

    final formMap = <String, dynamic>{
      'name': name,
      'category': category,
      'assetImage': await MultipartFile.fromFile(assetImagePath),
      'invoiceImage': await MultipartFile.fromFile(invoiceImagePath),
      if (invNum != null && invNum.isNotEmpty) 'invNum': invNum,
      if (serial != null && serial.isNotEmpty) 'serial': serial,
      if (costHalalas != null) 'costHalalas': costHalalas,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };

    final result = await _repository.registerBranchAsset(
      formData: FormData.fromMap(formMap),
    );

    handle(
      result,
      success: (_) => emit(
        FixedAssetsRegisterBranchAssetSuccess(
          closeAfterSuccess: closeAfterSuccess,
        ),
      ),
      failure: (failure) =>
          emit(FixedAssetsRegisterBranchAssetFailure(failure: failure)),
    );
  }
}
