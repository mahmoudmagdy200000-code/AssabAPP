class FixedAssetIncident {
  const FixedAssetIncident({
    required this.kind,
    required this.reportReason,
    required this.canCharge,
    this.originalHalalas,
    this.bookHalalas,
    this.employee,
    this.decision,
    this.decisionReason,
  });

  final String kind;
  final String reportReason;
  final bool canCharge;
  final int? originalHalalas;
  final int? bookHalalas;
  final String? employee;
  final String? decision;
  final String? decisionReason;

  static FixedAssetIncident? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    return FixedAssetIncident(
      kind: value['kind'] as String,
      reportReason: value['reason'] as String,
      canCharge: value['can_charge'] == true,
      originalHalalas: value['original_value_halalas'] as int?,
      bookHalalas: value['book_value_halalas'] as int?,
      employee: value['employee_name'] as String?,
      decision: value['decision'] as String?,
      decisionReason: value['decision_reason'] as String?,
    );
  }
}
