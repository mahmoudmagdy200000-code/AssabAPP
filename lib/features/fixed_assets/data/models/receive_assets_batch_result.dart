import 'package:equatable/equatable.dart';

class ReceiveAssetsSuccessItem extends Equatable {
  final String assetId;
  final String sessionId;
  final int receivedCount;
  final bool idempotentReplay;

  const ReceiveAssetsSuccessItem({
    required this.assetId,
    required this.sessionId,
    required this.receivedCount,
    this.idempotentReplay = false,
  });

  factory ReceiveAssetsSuccessItem.fromJson(Map<String, dynamic> json) {
    return ReceiveAssetsSuccessItem(
      assetId: (json['assetId'] ?? '').toString(),
      sessionId: (json['session_id'] ?? json['sessionId'] ?? '').toString(),
      receivedCount: (json['received_count'] ?? json['receivedCount'] ?? 1) is int
          ? (json['received_count'] ?? json['receivedCount'] ?? 1) as int
          : int.tryParse((json['received_count'] ?? '1').toString()) ?? 1,
      idempotentReplay: json['idempotent_replay'] == true,
    );
  }

  @override
  List<Object?> get props => [assetId, sessionId, receivedCount, idempotentReplay];
}

class ReceiveAssetsFailedItem extends Equatable {
  final String assetId;
  final String message;
  final int? code;

  const ReceiveAssetsFailedItem({
    required this.assetId,
    required this.message,
    this.code,
  });

  factory ReceiveAssetsFailedItem.fromJson(Map<String, dynamic> json) {
    final rawCode = json['code'];
    return ReceiveAssetsFailedItem(
      assetId: (json['assetId'] ?? '').toString(),
      message: (json['message'] ?? 'Receive failed').toString(),
      code: rawCode is int ? rawCode : int.tryParse(rawCode?.toString() ?? ''),
    );
  }

  @override
  List<Object?> get props => [assetId, message, code];
}

class ReceiveAssetsBatchResult extends Equatable {
  final List<ReceiveAssetsSuccessItem> received;
  final List<ReceiveAssetsFailedItem> failed;

  const ReceiveAssetsBatchResult({
    required this.received,
    required this.failed,
  });

  bool get isAllSuccess => received.isNotEmpty && failed.isEmpty;
  bool get isPartial => received.isNotEmpty && failed.isNotEmpty;
  bool get isAllFailed => received.isEmpty && failed.isNotEmpty;

  factory ReceiveAssetsBatchResult.fromApiResponse(dynamic raw) {
    if (raw is! Map) {
      return const ReceiveAssetsBatchResult(received: [], failed: []);
    }
    final map = Map<String, dynamic>.from(raw);
    final payload = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;

    final rawReceived = payload['received'];
    final rawFailed = payload['failed'] ?? payload['errors'];

    final received = rawReceived is List
        ? rawReceived
            .whereType<Map>()
            .map((e) => ReceiveAssetsSuccessItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <ReceiveAssetsSuccessItem>[];

    final failed = rawFailed is List
        ? rawFailed
            .whereType<Map>()
            .map((e) => ReceiveAssetsFailedItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <ReceiveAssetsFailedItem>[];

    return ReceiveAssetsBatchResult(received: received, failed: failed);
  }

  @override
  List<Object?> get props => [received, failed];
}
