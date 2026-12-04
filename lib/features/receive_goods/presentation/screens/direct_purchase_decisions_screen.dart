import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/dependency_injection.dart';
import '../../../../core/extensions/build_context_extensions.dart';

String _text(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};

List<Map<String, dynamic>> _rows(dynamic value) =>
    value is List ? value.whereType<Map>().map(_map).toList() : [];

List<String> _strings(dynamic value) =>
    value is List ? value.whereType<String>().toList() : [];

String _error(BuildContext context, Object error) {
  if (error is DioException) {
    final body = _map(error.response?.data);
    final detail = _map(body['error']);
    final message = Localizations.localeOf(context).languageCode == 'ar'
        ? detail['messageAr'] ?? detail['message'] ?? body['message']
        : detail['message'] ?? body['message'];
    if (message is String && message.isNotEmpty) return message;
  }
  return _text(
    context,
    'تعذّر إكمال الطلب. أعد المحاولة.',
    'Could not complete the request. Try again.',
  );
}

class DirectPurchaseDecisionsScreen extends StatefulWidget {
  const DirectPurchaseDecisionsScreen({super.key});

  static String label(BuildContext context) =>
      _text(context, 'فروق المشتريات', 'Purchase differences');

  @override
  State<DirectPurchaseDecisionsScreen> createState() =>
      _DirectPurchaseDecisionsScreenState();
}

class _DirectPurchaseDecisionsScreenState
    extends State<DirectPurchaseDecisionsScreen> {
  bool _returns = false;
  int _page = 1;
  late Future<Map<String, dynamic>> _data = _load();

  Future<Map<String, dynamic>> _load() async => _map(
    (await getIt<Dio>().get<dynamic>(
      'purchase/direct-decisions',
      queryParameters: {
        'kind': _returns ? 'returns' : 'receipts',
        'page': _page,
      },
    )).data,
  );

  void _refresh({int? page, bool? returns}) {
    setState(() {
      _returns = returns ?? _returns;
      _page = page ?? _page;
      _data = _load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(DirectPurchaseDecisionsScreen.label(context))),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(_text(context, 'الاستلام', 'Receipts')),
              ),
              ButtonSegment(
                value: true,
                label: Text(_text(context, 'المرتجعات', 'Returns')),
              ),
            ],
            selected: {_returns},
            onSelectionChanged: (selection) =>
                _refresh(returns: selection.single, page: 1),
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _refresh,
                    child: Text(_error(context, snapshot.error!)),
                  ),
                );
              }
              final data = snapshot.data ?? {};
              final rows = _rows(data['rows']);
              final lastPage = data['last_page'] as int? ?? 1;
              return RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  try {
                    await _data;
                  } on DioException {
                    // The future builder renders the request error.
                  }
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          _text(
                            context,
                            'لا توجد مراجعات معلّقة.',
                            'No pending reviews.',
                          ),
                        ),
                      ),
                    for (final row in rows)
                      ListTile(
                        title: Text('${row['number']}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => _DecisionDetail(
                                id: row['id'] as String,
                                number: row['number'] as String,
                                returns: _returns,
                              ),
                            ),
                          );
                          if (mounted) _refresh();
                        },
                      ),
                    if (_page > 1 || _page < lastPage)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _page > 1
                                ? () => _refresh(page: _page - 1)
                                : null,
                            child: Text(context.tr.back),
                          ),
                          Text('$_page / $lastPage'),
                          TextButton(
                            onPressed: _page < lastPage
                                ? () => _refresh(page: _page + 1)
                                : null,
                            child: Text(context.tr.continue_c),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _DecisionDetail extends StatefulWidget {
  const _DecisionDetail({
    required this.id,
    required this.number,
    required this.returns,
  });

  final String id;
  final String number;
  final bool returns;

  @override
  State<_DecisionDetail> createState() => _DecisionDetailState();
}

class _DecisionDetailState extends State<_DecisionDetail> {
  String get _receipt => 'purchase/receiving/${widget.id}';
  String get _return => 'purchase/returns/${widget.id}/refund-decision';
  Dio get _dio => getIt<Dio>();
  late Future<Map<String, dynamic>> _detail = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() async {
    if (widget.returns) return _map((await _dio.get<dynamic>(_return)).data);
    final excess = _map(
      (await _dio.get<dynamic>('$_receipt/decisions/excess')).data,
    );
    return {
      ...excess,
      if (_map(excess['invoice']).isNotEmpty)
        'price': _map(
          (await _dio.get<dynamic>('$_receipt/decisions/price')).data,
        ),
    };
  }

  Future<void> _send(String path, Map<String, dynamic> body) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _dio.post<dynamic>(path, data: body);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_text(context, 'تم الحفظ.', 'Saved.'))),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_error(context, error))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _detail = _load();
        });
      }
    }
  }

  Future<void> _decide(
    String path,
    String idKey,
    String id,
    String hash,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _DecisionReasonDialog(),
    );
    if (mounted && reason != null) {
      await _send(path, {
        'context_hash': hash,
        idKey: [id],
        'reason': reason,
      });
    }
  }

  Future<void> _record(Map<String, dynamic> data) async {
    final evidence = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) =>
          _EvidenceDialog(detail: data, returns: widget.returns),
    );
    if (mounted && evidence != null) {
      await _send(
        widget.returns ? '$_return/evidence' : '$_receipt/invoice',
        evidence,
      );
    }
  }

  Widget _line(
    String name,
    Map<String, dynamic> comparison,
    List<String> roles,
    VoidCallback approve, {
    VoidCallback? reject,
  }) {
    final permitted = _strings(
      comparison['required_roles'],
    ).any(roles.contains);
    final amount = comparison['variance_halalas'] as int?;
    final limit = comparison['limit_halalas'] as int?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleSmall),
            if (amount == null || limit == null)
              Text(
                _text(
                  context,
                  'بانتظار مستند السطر أو اعتماد الكمية.',
                  'Awaiting line evidence or the quantity decision.',
                ),
              )
            else ...[
              Text(
                _text(
                  context,
                  'الفرق ${(amount / 100).toStringAsFixed(2)} ريال · الحد ${(limit / 100).toStringAsFixed(2)} ريال',
                  'Difference ${(amount / 100).toStringAsFixed(2)} SAR · Limit ${(limit / 100).toStringAsFixed(2)} SAR',
                ),
              ),
              if (!permitted)
                Text(
                  _text(
                    context,
                    'بانتظار صاحب الصلاحية.',
                    'Waiting for the assigned approver.',
                  ),
                ),
              if (permitted)
                OverflowBar(
                  children: [
                    TextButton(
                      onPressed: _busy ? null : approve,
                      child: Text(_text(context, 'اعتماد', 'Approve')),
                    ),
                    if (reject != null)
                      TextButton(
                        onPressed: _busy ? null : reject,
                        child: Text(_text(context, 'رفض', 'Reject')),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.number)),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _detail,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _detail = _load()),
              child: Text(_error(context, snapshot.error!)),
            ),
          );
        }
        final data = snapshot.data ?? {};
        final roles = _strings(data['actor_roles']);
        final names = _map(data['item_names']);
        final quantityOrReturn = _map(data['lines']);
        final price = _map(data['price']);
        final priceRows = _rows(price['lines']).where(
          (line) =>
              line['price_approved'] != true &&
              (line['price_changed'] == true ||
                  line['invoice_unit_price'] == null),
        );
        final approvedSources = _strings(data['approved_source_ids']);
        final returnNames = {
          for (final row in _rows(data['evidence_items']))
            row['purchase_order_item_id']: row['name'],
        };
        final canRecord =
            roles.contains('branch-manager') &&
            (widget.returns || _rows(data['invoice_items']).isNotEmpty);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (canRecord)
              OutlinedButton(
                onPressed: _busy ? null : () => _record(data),
                child: Text(
                  widget.returns
                      ? _text(
                          context,
                          'تسجيل مستند المورد',
                          'Record supplier document',
                        )
                      : _text(
                          context,
                          'تسجيل سطور الفاتورة',
                          'Record invoice lines',
                        ),
                ),
              ),
            if (widget.returns && data['document_ref'] is String)
              ListTile(title: Text('${data['document_ref']}')),
            for (final entry in quantityOrReturn.entries)
              if (!approvedSources.contains(entry.key))
                _line(
                  '${names[entry.key] ?? returnNames[entry.key] ?? widget.number}',
                  _map(entry.value),
                  roles,
                  () => _decide(
                    widget.returns
                        ? '$_return/approve'
                        : '$_receipt/decisions/excess/approve',
                    widget.returns
                        ? 'purchase_order_item_ids'
                        : 'receipt_item_ids',
                    entry.key,
                    '${data['context_hash']}',
                  ),
                  reject: widget.returns
                      ? null
                      : () => _decide(
                          '$_receipt/decisions/excess/reject',
                          'receipt_item_ids',
                          entry.key,
                          '${data['context_hash']}',
                        ),
                ),
            if (priceRows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _text(
                    context,
                    'فرق سعر الفاتورة',
                    'Invoice price difference',
                  ),
                ),
              ),
            for (final line in priceRows)
              _line(
                '${names[line['receipt_item_id']] ?? widget.number}',
                _map(line['assessment']),
                roles,
                () => _decide(
                  '$_receipt/decisions/price/approve',
                  'receipt_item_ids',
                  '${line['receipt_item_id']}',
                  '${price['context_hash']}',
                ),
                reject: () => _decide(
                  '$_receipt/decisions/price/reject',
                  'receipt_item_ids',
                  '${line['receipt_item_id']}',
                  '${price['context_hash']}',
                ),
              ),
            if (quantityOrReturn.isEmpty && priceRows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _text(
                    context,
                    'لا توجد فروق جاهزة للاعتماد.',
                    'No differences ready for approval.',
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _DecisionReasonDialog extends StatefulWidget {
  const _DecisionReasonDialog();

  @override
  State<_DecisionReasonDialog> createState() => _DecisionReasonDialogState();
}

class _DecisionReasonDialogState extends State<_DecisionReasonDialog> {
  String _reason = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_text(context, 'سبب القرار', 'Decision reason')),
    content: TextField(
      autofocus: true,
      maxLength: 1000,
      onChanged: (value) => setState(() => _reason = value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr.back),
      ),
      FilledButton(
        onPressed: _reason.isEmpty
            ? null
            : () => Navigator.pop(context, _reason),
        child: Text(_text(context, 'تأكيد', 'Confirm')),
      ),
    ],
  );
}

class _EvidenceDialog extends StatefulWidget {
  const _EvidenceDialog({required this.detail, required this.returns});

  final Map<String, dynamic> detail;
  final bool returns;

  @override
  State<_EvidenceDialog> createState() => _EvidenceDialogState();
}

class _EvidenceDialogState extends State<_EvidenceDialog> {
  final _form = GlobalKey<FormState>();
  final Map<String, String> _values = {};
  late final List<Map<String, dynamic>> _items;
  late String _reference;
  late String _date;
  int? _taxRate;

  @override
  void initState() {
    super.initState();
    final invoice = _map(widget.detail['invoice']);
    _reference =
        '${(widget.returns ? widget.detail['document_ref'] : invoice['number']) ?? ''}';
    _date = '${invoice['date'] ?? ''}';
    _taxRate = invoice['tax_rate'] as int?;
    _items = _rows(
      widget.detail[widget.returns ? 'evidence_items' : 'invoice_items'],
    );
    for (final item in _items) {
      final halalas = item['credited_halalas'] as int?;
      _values[_id(item)] = widget.returns
          ? (halalas == null ? '' : (halalas / 100).toStringAsFixed(2))
          : '${item['invoice_unit_price'] ?? ''}';
    }
  }

  String _id(Map<String, dynamic> row) =>
      '${row[widget.returns ? 'return_item_id' : 'purchase_order_item_id']}';

  int _halalas(String price) {
    final parts = price.split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      widget.returns
          ? {
              'document_ref': _reference,
              'lines': [
                for (final item in _items)
                  {
                    'return_item_id': _id(item),
                    'credited_halalas': _halalas(_values[_id(item)]!),
                  },
              ],
            }
          : {
              'invoice_number': _reference,
              'invoice_date': _date,
              'tax_rate': _taxRate,
              'invoice_lines': [
                for (final item in _items)
                  {
                    'purchase_order_item_id': _id(item),
                    'unit_price': _values[_id(item)],
                  },
              ],
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final invalid = _text(context, 'قيمة غير صالحة', 'Invalid value');
    final format = widget.returns
        ? RegExp(r'^\d{1,10}(\.\d{1,2})?$')
        : RegExp(r'^\d{1,10}(\.\d{1,6})?$');
    return AlertDialog(
      title: Text(
        widget.returns
            ? _text(context, 'مستند المورد', 'Supplier document')
            : _text(context, 'سطور الفاتورة', 'Invoice lines'),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: _reference,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: _text(context, 'رقم المستند', 'Document number'),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? invalid : null,
                onChanged: (value) => _reference = value.trim(),
              ),
              if (!widget.returns) ...[
                TextFormField(
                  initialValue: _date,
                  decoration: InputDecoration(
                    labelText: _text(
                      context,
                      'تاريخ الفاتورة (YYYY-MM-DD)',
                      'Invoice date (YYYY-MM-DD)',
                    ),
                  ),
                  validator: (value) =>
                      DateTime.tryParse(value ?? '') == null ? invalid : null,
                  onChanged: (value) => _date = value.trim(),
                ),
                DropdownButtonFormField<int>(
                  initialValue: _taxRate,
                  decoration: InputDecoration(
                    labelText: _text(context, 'نسبة الضريبة', 'VAT rate'),
                  ),
                  validator: (value) => value == null ? invalid : null,
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('0% VAT')),
                    DropdownMenuItem(value: 15, child: Text('15% VAT')),
                  ],
                  onChanged: (value) => _taxRate = value,
                ),
              ],
              for (final item in _items)
                TextFormField(
                  initialValue: _values[_id(item)],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '${item['name']} × ${item['quantity']}',
                    helperText: widget.returns
                        ? _text(
                            context,
                            'القيمة المعادة للسطر قبل الضريبة بالريال',
                            'Pre-tax credit for this line in SAR',
                          )
                        : _text(
                            context,
                            'سعر الوحدة قبل الضريبة بالريال',
                            'Pre-tax unit price in SAR',
                          ),
                  ),
                  validator: (value) =>
                      format.hasMatch((value ?? '').trim()) ? null : invalid,
                  onChanged: (value) => _values[_id(item)] = value.trim(),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr.back),
        ),
        FilledButton(
          onPressed: _items.isEmpty ? null : _save,
          child: Text(_text(context, 'حفظ', 'Save')),
        ),
      ],
    );
  }
}
