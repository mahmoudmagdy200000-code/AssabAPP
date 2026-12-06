import 'package:assab/shared/models/meta_model/meta_model.dart';

import '../../../../core/enums/shift_status/shift_handover_status.dart';

class HandoversResponse {
  final List<HandoversResponseItem> data;
  final MetaModel meta;

  const HandoversResponse({required this.data, required this.meta});

  factory HandoversResponse.fromJson(Map<String, dynamic> json) {
    return HandoversResponse(
      data: (json['data'] as List)
          .map((e) => HandoversResponseItem.fromJson(e))
          .toList(),
      meta: MetaModel.fromJson(json['meta']),
    );
  }
}

class HandoversResponseItem {
  final String id;
  final String shiftDate;
  final String shiftDateIso;
  final HandoverStatus status;
  final num? cashGiven;
  final String variance;
  final num varianceAmount;
  final String cashFrom;
  final String? handoverToId;
  final String? handoverToName;
  final String? receiptId;
  final String? acceptanceMessage;
  final String? responsibilityReviewedAt;
  final String? acceptedAt;
  final String? respondedAt;
  final String? updatedAt;
  final bool? isIncoming;
  final bool? isOutgoing;
  final bool? canBeAccepted;

  const HandoversResponseItem({
    required this.id,
    required this.shiftDate,
    required this.shiftDateIso,
    required this.status,
    required this.cashGiven,
    required this.variance,
    required this.varianceAmount,
    required this.cashFrom,
    this.handoverToId,
    this.handoverToName,
    this.receiptId,
    required this.acceptanceMessage,
    this.responsibilityReviewedAt,
    this.acceptedAt,
    this.respondedAt,
    this.updatedAt,
    this.isIncoming,
    this.isOutgoing,
    this.canBeAccepted,
  });

  String? get displayReviewedAt {
    for (final candidate in [
      responsibilityReviewedAt,
      acceptedAt,
      respondedAt,
      updatedAt,
    ]) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }

  factory HandoversResponseItem.fromJson(Map<String, dynamic> json) {
    return HandoversResponseItem(
      id: (json['id'] ?? '').toString(),
      shiftDate: (json['shift_date'] as String?) ?? '',
      shiftDateIso: (json['shift_date_iso'] as String?) ?? '',
      status: handoverStatusFromJson(json['status'] as String?),
      cashGiven: json['cash_given'] is num ? (json['cash_given'] as num) : num.tryParse(json['cash_given']?.toString() ?? ''),
      responsibilityReviewedAt: json['responsibility_reviewed_at']?.toString(),
      acceptedAt: (json['accepted_at'] ?? json['approved_at'])?.toString(),
      respondedAt: (json['responded_at'] ?? json['reviewed_at'])?.toString(),
      updatedAt: json['updated_at']?.toString(),
      variance: (json['variance'] ?? '').toString(),
      varianceAmount: json['variance_amount'] is num ? (json['variance_amount'] as num) : (num.tryParse(json['variance_amount']?.toString() ?? '') ?? 0),
      cashFrom: (json['cash_from'] ?? 'N/A').toString(),
      handoverToId: json['handover_to_id']?.toString(),
      handoverToName: json['handover_to_name'] as String?,
      receiptId: json['receipt_id']?.toString(),
      acceptanceMessage: json['acceptance_message'] as String?,
      isIncoming: json['is_incoming'] as bool?,
      isOutgoing: json['is_outgoing'] as bool?,
      canBeAccepted: json['can_be_accepted'] as bool? ?? false,
    );
  }
}
