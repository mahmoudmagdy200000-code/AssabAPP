import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/dependency_injection.dart';
import '../../../../core/extensions/build_context_extensions.dart';
import '../../../../core/extensions/number_extensions.dart';
import '../../../../core/styles/app_styles.dart';
import '../../data/models/fixed_assets_active_handover_session_summary_response.dart';

/// Displays discrepancy notes and fetches private handover evidence via
/// authenticated [Dio] so private attachment access control is preserved.
Future<void> showHandoverDiscrepancyEvidenceSheet(
  BuildContext context, {
  required FixedAssetsActiveHandoverSessionSummaryRecordedDiscrepancies
  discrepancy,
}) {
  final isAr = Localizations.localeOf(context).languageCode == 'ar';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.theme.scaffoldBackgroundColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            discrepancy.assetName,
            style: AppStyles.s16W600.copyWith(color: context.customColor.text1),
          ),
          4.verticalSpace,
          Text(
            '${discrepancy.assetCode} · ${discrepancy.zoneName}',
            style: AppStyles.s12W400.copyWith(color: context.customColor.text3),
          ),
          if (discrepancy.note.trim().isNotEmpty) ...[
            12.verticalSpace,
            Text(
              discrepancy.note,
              style: AppStyles.s14W400.copyWith(
                color: context.customColor.text1,
              ),
            ),
          ],
          14.verticalSpace,
          if (discrepancy.evidenceUrl.trim().isEmpty)
            Text(
              isAr
                  ? 'لا توجد صورة مرفقة لهذا الاختلاف'
                  : 'No discrepancy photo attached',
              style: AppStyles.s13W400.copyWith(
                color: context.customColor.text3,
              ),
            )
          else
            FutureBuilder<Response<List<int>>>(
              future: getIt<Dio>().get<List<int>>(
                discrepancy.evidenceUrl,
                options: Options(responseType: ResponseType.bytes),
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return SizedBox(
                    height: 180.h,
                    child: const Center(child: CircularProgressIndicator()),
                  );
                }
                final bytes = snapshot.data?.data;
                if (snapshot.hasError || bytes == null || bytes.isEmpty) {
                  return Text(
                    isAr
                        ? 'تعذر تحميل مرفق الاختلاف المصرح به'
                        : 'Unable to load authorized discrepancy attachment',
                    style: AppStyles.s13W400.copyWith(
                      color: context.customColor.text3,
                    ),
                  );
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: Image.memory(
                    Uint8List.fromList(bytes),
                    height: 240.h,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                );
              },
            ),
        ],
      ),
    ),
  );
}
