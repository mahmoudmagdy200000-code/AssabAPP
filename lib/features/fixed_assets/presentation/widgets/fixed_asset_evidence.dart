import 'dart:typed_data';

import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/widgets/app_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class FixedAssetEvidence extends StatefulWidget {
  const FixedAssetEvidence({
    super.key,
    required this.apiPath,
    this.height = 160,
  });

  final String apiPath;
  final double height;

  @override
  State<FixedAssetEvidence> createState() => _FixedAssetEvidenceState();
}

class _FixedAssetEvidenceState extends State<FixedAssetEvidence> {
  late Future<Uint8List?> _evidence = _load();

  void _retry() {
    final request = _load();
    setState(() {
      _evidence = request;
    });
  }

  Future<Uint8List?> _load() async {
    final path = Uri.parse(
      widget.apiPath,
    ).path.replaceFirst(RegExp(r'^/api/'), '');
    if (!path.startsWith('v1/branch-manager/fixed-assets/') &&
        !path.startsWith('brand-owner/fixed-assets/requests/')) {
      return null;
    }
    final response = await getIt<Dio>().get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    return bytes == null || bytes.isEmpty ? null : Uint8List.fromList(bytes);
  }

  @override
  Widget build(BuildContext context) {
    if (Uri.tryParse(widget.apiPath)?.path.startsWith('/storage/') ?? false) {
      return AppNetworkImage(image: widget.apiPath, height: widget.height);
    }
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return FutureBuilder<Uint8List?>(
      future: _evidence,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (state.hasError) {
          return TextButton(
            onPressed: _retry,
            child: Text(
              ar
                  ? 'تعذر عرض الدليل. أعد المحاولة'
                  : 'Could not load evidence. Retry',
            ),
          );
        }
        final bytes = state.data;
        if (bytes == null) {
          return Text(ar ? 'لا يوجد مرفق' : 'No attachment');
        }
        return Image.memory(
          bytes,
          height: widget.height,
          fit: BoxFit.contain,
          semanticLabel: ar ? 'دليل الواقعة' : 'Incident evidence',
        );
      },
    );
  }
}
