import 'package:assab/core/di/dependency_injection.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../data/models/fixed_asset_incident.dart';

class FixedAssetIncidentPanel extends StatefulWidget {
  const FixedAssetIncidentPanel({
    super.key,
    required this.incident,
    required this.source,
    required this.reportId,
    required this.onDecision,
  });

  final FixedAssetIncident incident;
  final String source;
  final String reportId;
  final VoidCallback onDecision;

  @override
  State<FixedAssetIncidentPanel> createState() =>
      _FixedAssetIncidentPanelState();
}

class _FixedAssetIncidentPanelState extends State<FixedAssetIncidentPanel> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  String get _path =>
      'brand-owner/fixed-assets/requests/${widget.source}/${widget.reportId}';

  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _text(String ar, String en) => _ar ? ar : en;

  String _decision(String value) =>
      FixedAssetIncident.decisionLabel(value, arabic: _ar);

  Future<void> _submit(String value) async {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(
        () => _error = _text('أدخل سبب القرار', 'Enter a decision reason'),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_decision(value)),
        content: Text(
          widget.source == 'modification'
              ? '${value == 'reject' ? _text('سيُرفض تغيير حالة الأصل المقترح.', 'The proposed asset condition change will be rejected.') : _text('سيُعتمد تغيير حالة الأصل المقترح.', 'The proposed asset condition change will be approved.')}\n\n$reason'
              : reason,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_text('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_text('تأكيد', 'Confirm')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await getIt<Dio>().post<void>(
        '$_path/incident-decision',
        data: {'decision': value, 'reason': reason},
      );
      if (mounted) widget.onDecision();
    } on DioException catch (e) {
      final data = e.response?.data;
      final errors = data is Map ? data['errors'] : null;
      final message = _ar && errors is Map
          ? errors['messageAr']
          : data is Map
          ? data['message']
          : null;
      if (mounted) {
        setState(
          () => _error = message is String
              ? message
              : _text('تعذر حفظ القرار', 'Could not save the decision'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final incident = widget.incident;
    final missing = _text('غير موثق', 'Undocumented');
    String amount(int? value) {
      if (value == null) return missing;
      final magnitude = value.abs();
      final sign = value < 0 ? '-' : '';
      return '$sign${magnitude ~/ 100}.${(magnitude % 100).toString().padLeft(2, '0')} SAR';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              incident.kind == 'loss'
                  ? _text('بلاغ فقد', 'Loss report')
                  : _text('بلاغ تلف', 'Damage report'),
            ),
            Text(
              '${_text('قيمة الجرد الأولي', 'Original inventory value')} · ${amount(incident.originalHalalas)}',
            ),
            Text(
              '${_text('القيمة الدفترية التاريخية', 'Historical book value')} · ${amount(incident.bookHalalas)}',
            ),
            Text(
              '${_text('الموظف المسؤول', 'Responsible employee')} · ${incident.employee ?? missing}',
            ),
            Text(incident.reportReason),
            const SizedBox(height: 8),
            if (incident.decision case final decision?) ...[
              Text(_decision(decision)),
              Text(incident.decisionReason ?? ''),
            ] else ...[
              TextField(
                controller: _reason,
                enabled: !_busy,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: _text('سبب القرار', 'Decision reason'),
                  errorText: _error,
                ),
              ),
              if (!incident.canCharge)
                Text(
                  _text(
                    'يتطلب التحميل قيمة وموظفاً موثقين',
                    'Charging requires a documented value and employee',
                  ),
                ),
              if (_busy) const LinearProgressIndicator(),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: _busy || !incident.canCharge
                        ? null
                        : () => _submit('charge'),
                    child: Text(_decision('charge')),
                  ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _submit('close_without_charge'),
                    child: Text(_decision('close_without_charge')),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _submit('reject'),
                    child: Text(_decision('reject')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
