import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/di/dependency_injection.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FixedAssetIncidentFields extends StatefulWidget {
  const FixedAssetIncidentFields({
    super.key,
    required this.fieldPrefix,
    required this.assetId,
  });

  final String fieldPrefix;
  final String assetId;

  @override
  State<FixedAssetIncidentFields> createState() =>
      _FixedAssetIncidentFieldsState();
}

class _FixedAssetIncidentFieldsState extends State<FixedAssetIncidentFields> {
  Future<List<Map<String, dynamic>>>? _incidents;

  void _refresh() {
    final request = _load();
    setState(() {
      _incidents = request;
    });
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final result = await getIt<Dio>().get<Map<String, dynamic>>(
      'v1/branch-manager/fixed-assets/assets/${widget.assetId}/incidents',
    );
    return (result.data?['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final validation = context.watch<ValidationCubit>();
    final kindKey = '${widget.fieldPrefix}IncidentKind';
    final idKey = '${widget.fieldPrefix}IncidentId';
    final previousKey = '${widget.fieldPrefix}IncidentPreviousId';
    final kind = validation.state.getTypedValue<String>(kindKey) ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: kind,
          decoration: InputDecoration(
            labelText: ar ? 'نوع البلاغ' : 'Report type',
          ),
          items: [
            DropdownMenuItem(
              value: '',
              child: Text(ar ? 'تحديث الحالة' : 'Condition update'),
            ),
            DropdownMenuItem(
              value: 'loss',
              child: Text(ar ? 'فقد أصل' : 'Asset loss'),
            ),
            DropdownMenuItem(
              value: 'damage',
              child: Text(ar ? 'تلف أصل' : 'Asset damage'),
            ),
          ],
          onChanged: (value) {
            validation.validateFieldAndStoreTypedValue<String>(
              fieldName: kindKey,
              value: value ?? '',
            );
            validation.validateFieldAndStoreTypedValue<String>(
              fieldName: idKey,
              value: '',
            );
            validation.validateFieldAndStoreTypedValue<String>(
              fieldName: previousKey,
              value: '',
            );
            if (value?.isNotEmpty ?? false) {
              _refresh();
            }
          },
        ),
        if (kind.isNotEmpty)
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _incidents ??= _load(),
            builder: (context, state) {
              if (state.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (state.hasError) {
                return TextButton(
                  onPressed: _refresh,
                  child: Text(
                    ar
                        ? 'تعذر تحميل الوقائع. أعد المحاولة'
                        : 'Could not load incidents. Retry',
                  ),
                );
              }
              final records = state.data ?? [];
              if (records.isEmpty) {
                return Text(
                  ar
                      ? 'لا توجد وقائع مسجلة لهذا الأصل'
                      : 'No incidents recorded for this asset',
                );
              }
              final selected = validation.state.getTypedValue<String>(idKey);
              final options = records.where((value) => value['kind'] == kind);
              return DropdownButtonFormField<String>(
                key: ValueKey(kind),
                initialValue:
                    selected == '' &&
                        (validation.state
                                .getTypedValue<String>(previousKey)
                                ?.isNotEmpty ??
                            false)
                    ? ''
                    : options.any((value) => value['id'] == selected)
                    ? selected
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: ar
                      ? 'ربط واقعة أو تسجيل واقعة جديدة'
                      : 'Link an incident or report a new one',
                ),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(ar ? 'واقعة جديدة' : 'New incident'),
                  ),
                  for (final record in options)
                    DropdownMenuItem(
                      value: record['id'] as String,
                      child: Text(
                        record['reason'] as String,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  validation.validateFieldAndStoreTypedValue<String>(
                    fieldName: idKey,
                    value: value ?? '',
                  );
                  validation.validateFieldAndStoreTypedValue<String>(
                    fieldName: previousKey,
                    value: records.first['id'] as String,
                  );
                },
              );
            },
          ),
      ],
    );
  }
}
