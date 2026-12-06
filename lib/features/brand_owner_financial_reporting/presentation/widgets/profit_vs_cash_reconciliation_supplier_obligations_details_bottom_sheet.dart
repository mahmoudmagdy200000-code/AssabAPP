import 'package:assab/core/constants/app_assets.dart';
import 'package:assab/core/extensions/build_context_extensions.dart';
import 'package:assab/core/extensions/number_extensions.dart';
import 'package:assab/core/styles/app_styles.dart';
import 'package:assab/core/widgets/app_padding_widget.dart';
import 'package:assab/core/widgets/app_svg.dart';
import 'package:assab/core/widgets/container_custom_text_field.dart';
import 'package:assab/core/widgets/saudi_riyal_svg_widget.dart';
import 'package:flutter/material.dart';

import '../../../../generated/l10n.dart';
import '../../domain/entities/profit_vs_cash_reconciliation_entity.dart';

class ProfitVsCashReconciliationSupplierObligationsDetailsBottomSheet
    extends StatelessWidget {
  final SupplierObligationsEntity data;

  const ProfitVsCashReconciliationSupplierObligationsDetailsBottomSheet({
    super.key,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final items = data.items;

    return Scaffold(
      body: AppPaddingWidget(
        top: 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'تفاصيل فواتير الموردين المعلقة'
                  : 'Pending Supplier Invoices',
              style: AppStyles.s16W500.copyWith(
                color: context.customColor.text1,
              ),
            ),
            5.verticalSpace,
            Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'حالة السداد تُتابع في النظام المحاسبي الخارجي.'
                  : 'Payment status is tracked in the external accounting system.',
              style: AppStyles.s12W400.copyWith(
                color: context.customColor.text3,
              ),
            ),
            10.verticalSpace,
            Container(
              decoration: BoxDecoration(
                color: context.customColor.text2,
                borderRadius: BorderRadius.circular(15.r),
              ),
              padding: EdgeInsets.all(8.r),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isLast = index == items.length - 1;
                  return Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.customColor.reversedTextColor,
                      borderRadius: BorderRadius.circular(15.r),
                    ),
                    padding: EdgeInsets.all(10.r),
                    margin: EdgeInsets.only(bottom: isLast ? 0 : 10.r),
                    child: Wrap(
                      runSpacing: 10.r,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runAlignment: WrapAlignment.start,
                      children: [
                        AppSvg(
                          assetName: AppAssets.myLedger,
                          width: 16.r,
                          colorFilter: ColorFilter.mode(
                            context.customColor.text1,
                            BlendMode.srcIn,
                          ),
                        ),
                        10.horizontalSpace,
                        Text(
                          item.name,
                          style: AppStyles.s13W500.copyWith(
                            color: context.customColor.text1,
                          ),
                        ),
                        10.horizontalSpace,
                        15.horizontalSpace,
                        const SaudiRiyalSvgWidget(),
                        3.horizontalSpace,
                        Text(
                          item.amount.toStringAsFixed(0),
                          style: AppStyles.s13W500.copyWith(
                            color: context.customColor.text1,
                          ),
                        ),
                        15.horizontalSpace,
                        Text(
                          S.current.followupProfit,
                          style: AppStyles.s13W400.copyWith(
                            color: context.customColor.text4,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            10.verticalSpace,
            Row(
              children: [
                AppSvg(
                  assetName: AppAssets.search,
                  width: 20.r,
                  colorFilter: ColorFilter.mode(
                    context.customColor.text1,
                    BlendMode.srcIn,
                  ),
                ),
                5.horizontalSpace,
                Flexible(
                  child: Text(
                    S.of(context).reasonForObligations,
                    style: AppStyles.s14W500.copyWith(
                      color: context.customColor.text3,
                    ),
                  ),
                ),
              ],
            ),
            5.verticalSpace,
            ContainerCustomTextField(
              borderColor: Colors.transparent,
              child: Text(
                Localizations.localeOf(context).languageCode == 'ar'
                    ? 'الفواتير المعلقة المسجلة في عصب لا تؤكد حالة السداد. تُتابع حالة السداد في النظام المحاسبي الخارجي.'
                    : 'Pending invoices recorded in Assab do not confirm payment status. Payment is tracked in the external accounting system.',
                style: AppStyles.s14W500.copyWith(
                  color: context.customColor.text1,
                ),
              ),
            ),
            10.verticalSpace,
            Text(
              S.of(context).totalObligations,
              style: AppStyles.s14W500.copyWith(
                color: context.customColor.text3,
              ),
            ),
            5.verticalSpace,
            ContainerCustomTextField(
              borderColor: Colors.transparent,
              child: Column(
                children: [
                  Text(
                    S.of(context).totalObligations,
                    style: AppStyles.s12W500.copyWith(
                      color: context.customColor.text3,
                    ),
                  ),
                  5.verticalSpace,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SaudiRiyalSvgWidget(),
                      5.horizontalSpace,
                      Text(
                        data.total.toStringAsFixed(0),
                        style: AppStyles.s16W500.copyWith(
                          color: context.customColor.text1,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
