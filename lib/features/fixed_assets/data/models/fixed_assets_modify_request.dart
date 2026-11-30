import 'dart:io';
import 'package:dio/dio.dart';

class FixedAssetsModifyRequest {
  final String assetId;
  final String newStatus;
  final String reason;
  final File attachment;
  final List<String> doneActions;
  final String nextAction;
  final String approvalRequestOwnerNote;
  final String? incidentKind;
  final String? incidentId;
  final String? incidentPreviousId;

  FixedAssetsModifyRequest({
    required this.assetId,
    required this.newStatus,
    required this.reason,
    required this.attachment,
    required this.doneActions,
    required this.nextAction,
    required this.approvalRequestOwnerNote,
    this.incidentKind,
    this.incidentId,
    this.incidentPreviousId,
  });

  Future<FormData> toFormData() async {
    final formData = FormData();

    formData.fields.addAll([
      MapEntry('asset_id', assetId),
      MapEntry('new_status', newStatus),
      MapEntry('reason', reason),
      MapEntry('next_action', nextAction),
      MapEntry('approval_request_owner_note', approvalRequestOwnerNote),
      if (incidentKind case final kind? when kind.isNotEmpty)
        MapEntry('incident_kind', kind),
      if ((incidentKind?.isNotEmpty ?? false) &&
          (incidentId?.isNotEmpty ?? false))
        MapEntry('incident_id', incidentId!),
      if ((incidentKind?.isNotEmpty ?? false) &&
          (incidentPreviousId?.isNotEmpty ?? false))
        MapEntry('incident_previous_id', incidentPreviousId!),
    ]);

    for (final action in doneActions) {
      formData.fields.add(MapEntry('done_actions[]', action));
    }

    formData.files.add(
      MapEntry(
        'attachment',
        await MultipartFile.fromFile(
          attachment.path,
          filename: attachment.path.split('/').last,
        ),
      ),
    );

    return formData;
  }
}
