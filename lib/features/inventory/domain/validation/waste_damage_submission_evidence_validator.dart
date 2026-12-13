import '../../data/models/create_wast_and_damage_request.dart';

/// Client-side preflight for the W04 final-submission evidence contract.
/// Draft saving stays independent from this validator.
class WasteDamageSubmissionEvidenceValidator {
  const WasteDamageSubmissionEvidenceValidator._();

  static bool isReady(Iterable<WastAndDamageItem> items) => items.every(
    (item) =>
        item.reason?.trim().isNotEmpty == true && item.photo != null,
  );
}
