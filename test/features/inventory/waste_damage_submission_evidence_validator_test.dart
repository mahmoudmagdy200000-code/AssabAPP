import 'dart:io';

import 'package:assab/features/inventory/data/models/create_wast_and_damage_request.dart';
import 'package:assab/features/inventory/domain/validation/waste_damage_submission_evidence_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WasteDamageSubmissionEvidenceValidator', () {
    for (final problemType in ['waste', 'damage']) {
      for (final amount in [19.99, 20.00, 20.01]) {
        test('$problemType at $amount requires a photo before submission', () {
          final withoutPhoto = _item(
            problemType: problemType,
            amount: amount,
          );
          final withPhoto = _item(
            problemType: problemType,
            amount: amount,
            photo: File('evidence.jpg'),
          );

          expect(
            WasteDamageSubmissionEvidenceValidator.isReady([withoutPhoto]),
            isFalse,
          );
          expect(
            WasteDamageSubmissionEvidenceValidator.isReady([withPhoto]),
            isTrue,
          );
        });
      }
    }

    test('a missing reason is rejected even when a photo is attached', () {
      expect(
        WasteDamageSubmissionEvidenceValidator.isReady([
          _item(reason: null, photo: File('evidence.jpg')),
        ]),
        isFalse,
      );
    });

    test('an empty draft request does not require submission evidence', () {
      expect(WasteDamageSubmissionEvidenceValidator.isReady(const []), isTrue);
    });
  });
}

WastAndDamageItem _item({
  String problemType = 'waste',
  double amount = 19.99,
  String? reason = 'expired_product',
  File? photo,
}) => WastAndDamageItem(
  problemType: problemType,
  quantity: 1,
  pricePerUnit: amount,
  reason: reason,
  photo: photo,
);
