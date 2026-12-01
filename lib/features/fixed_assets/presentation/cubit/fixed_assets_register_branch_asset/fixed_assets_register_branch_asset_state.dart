part of 'fixed_assets_register_branch_asset_cubit.dart';

sealed class FixedAssetsRegisterBranchAssetState extends Equatable {
  const FixedAssetsRegisterBranchAssetState();

  @override
  List<Object> get props => [];
}

final class FixedAssetsRegisterBranchAssetInitial
    extends FixedAssetsRegisterBranchAssetState {}

final class FixedAssetsRegisterBranchAssetLoading
    extends FixedAssetsRegisterBranchAssetState {}

final class FixedAssetsRegisterBranchAssetSuccess
    extends FixedAssetsRegisterBranchAssetState {
  final bool closeAfterSuccess;

  const FixedAssetsRegisterBranchAssetSuccess({
    required this.closeAfterSuccess,
  });

  @override
  List<Object> get props => [closeAfterSuccess];
}

final class FixedAssetsRegisterBranchAssetFailure
    extends FixedAssetsRegisterBranchAssetState {
  final ApiFailure failure;

  const FixedAssetsRegisterBranchAssetFailure({required this.failure});

  @override
  List<Object> get props => [failure];
}
