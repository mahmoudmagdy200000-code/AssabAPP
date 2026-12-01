part of 'fixed_assets_receive_assets_cubit.dart';

sealed class FixedAssetsReceiveAssetsState extends Equatable {
  const FixedAssetsReceiveAssetsState();

  @override
  List<Object> get props => [];
}

final class FixedAssetsReceiveAssetsInitial
    extends FixedAssetsReceiveAssetsState {}

final class FixedAssetsReceiveAssetsLoading
    extends FixedAssetsReceiveAssetsState {}

final class FixedAssetsReceiveAssetsSuccess
    extends FixedAssetsReceiveAssetsState {
  final ReceiveAssetsBatchResult result;

  const FixedAssetsReceiveAssetsSuccess({
    this.result = const ReceiveAssetsBatchResult(received: [], failed: []),
  });

  @override
  List<Object> get props => [result];
}

final class FixedAssetsReceiveAssetsPartial
    extends FixedAssetsReceiveAssetsState {
  final ReceiveAssetsBatchResult result;

  const FixedAssetsReceiveAssetsPartial({required this.result});

  @override
  List<Object> get props => [result];
}

final class FixedAssetsReceiveAssetsAllFailed
    extends FixedAssetsReceiveAssetsState {
  final ReceiveAssetsBatchResult result;

  const FixedAssetsReceiveAssetsAllFailed({required this.result});

  @override
  List<Object> get props => [result];
}

final class FixedAssetsReceiveAssetsFailure
    extends FixedAssetsReceiveAssetsState {
  final ApiFailure failure;

  const FixedAssetsReceiveAssetsFailure({required this.failure});

  @override
  List<Object> get props => [failure];
}
