import 'package:assab/features/fixed_assets/data/models/fixed_assets_transfer_and_dispose_request.dart';
import 'package:assab/features/fixed_assets/domain/enums/fixed_assets_transfers_and_disposal_enum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('legacy transfer request never sends client-controlled autoApprove', () {
    final request = FixedAssetsTransferAndDisposeRequest(
      type: FixedAssetsTransfersAndDisposalEnum.transferToBranch,
      branchId: 'destination-branch',
      disposalDate: null,
      disposalTime: null,
      disposalMethod: null,
      assets: [
        FixedAssetsTransferAndDisposeItem(
          assetId: 'asset-id',
          transferReason: 'Authorized relocation',
          documentationPhotos: null,
          disposalReason: null,
          conditionDescription: null,
          visualEvidence: null,
        ),
      ],
    );

    final form = request.toFormData();
    expect(form.fields.any((field) => field.key == 'autoApprove'), isFalse);
    expect(
      form.fields.any(
        (field) =>
            field.key == 'branchId' && field.value == 'destination-branch',
      ),
      isTrue,
    );
  });
}
