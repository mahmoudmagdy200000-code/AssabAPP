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

  static String decisionLabel(String value, {required bool arabic}) =>
      switch (value) {
        'charge' => arabic ? 'تحميل مديونية' : 'Charge employee debt',
        'close_without_charge' =>
          arabic ? 'إقفال بدون تحميل' : 'Close without charge',
        'reject' => arabic ? 'رفض البلاغ' : 'Reject incident',
        _ => arabic ? 'بانتظار القرار' : 'Decision pending',
      };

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
