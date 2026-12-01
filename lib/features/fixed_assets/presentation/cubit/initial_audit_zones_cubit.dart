import 'package:assab/core/errors/api_failure.dart';
import 'package:assab/core/utils/future_api_result.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/fixed_assets_zones_response.dart';
import '../../data/repositories/fixed_assets_repository.dart';

class InitialAuditZonesState {
  const InitialAuditZonesState({this.inventory, this.busy = false, this.loadFailed = false});

  final FixedAssetsZonesResponse? inventory;
  final bool busy;
  final bool loadFailed;
}

class InitialAuditZonesCubit extends Cubit<InitialAuditZonesState> {
  InitialAuditZonesCubit(this._repository) : super(const InitialAuditZonesState());

  final FixedAssetsRepository _repository;

  Future<void> refresh() async {
    if (state.busy) return;
    emit(InitialAuditZonesState(inventory: state.inventory, busy: true));
    await _reload();
  }

  Future<void> _reload() async {
    final result = await _repository.getZonesAssets();
    if (isClosed) return;
    if (result.isCancelled) {
      emit(InitialAuditZonesState(inventory: state.inventory, loadFailed: true));
      return;
    }
    result.when(
      success: (inventory) => emit(InitialAuditZonesState(inventory: inventory)),
      failure: (_) => emit(InitialAuditZonesState(inventory: state.inventory, loadFailed: true)),
    );
  }

  Future<void> save(String name, {String? zoneId, required void Function(ApiFailure?) onResult}) =>
      _mutate(() => zoneId == null ? _repository.createZone(name) : _repository.renameZone(zoneId, name), onResult);

  Future<void> delete(String zoneId, void Function(ApiFailure?) onResult) =>
      _mutate(() => _repository.deleteZone(zoneId), onResult);

  Future<void> _mutate(FutureApiResult<void> Function() request, void Function(ApiFailure?) onResult) async {
    if (state.busy) return;
    final previous = state;
    emit(InitialAuditZonesState(inventory: previous.inventory, busy: true, loadFailed: previous.loadFailed));
    final result = await request();
    if (isClosed) return;
    if (result.isCancelled) {
      emit(previous);
      return;
    }
    await result.when(
      success: (_) async {
        await _reload();
        if (!isClosed) onResult(null);
      },
      failure: (failure) async {
        emit(previous);
        onResult(failure);
      },
    );
  }
}
