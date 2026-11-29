import 'package:assab/core/constants/app_assets.dart';
import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/extensions/build_context_extensions.dart';
import 'package:assab/core/extensions/number_extensions.dart';
import 'package:assab/core/widgets/app_button.dart';
import 'package:assab/core/widgets/app_svg.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class InitialAuditBottomButtonsWidget extends StatelessWidget {
  const InitialAuditBottomButtonsWidget({super.key});

  void _submit(BuildContext context, {required bool closeAfterSuccess}) {
    final values = context.read<ValidationCubit>().state.fieldsValue;
    final name = (values['name'] ?? '').trim();
    final assetImagePath = (values['assetImagePath'] ?? '').trim();
    final invoiceImagePath = (values['invoiceImagePath'] ?? '').trim();
    final assignedZoneId = (values['assignedZoneId'] ?? '').trim();
    final assetTypeId = (values['assetTypeId'] ?? '').trim();
    final rawTotal = (values['totalAssets'] ?? '').trim();
    final quantity = int.tryParse(rawTotal);
    final rawStatus = (values['status'] ?? '').trim().toLowerCase();
    final condition = switch (rawStatus) {
      'problem' => 'problem',
      'maintenance' || 'need_attention' => 'maintenance',
      _ => 'excellent',
    };

    if (name.isEmpty || assetImagePath.isEmpty || invoiceImagePath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${context.tr.name} / ${context.tr.documentationPhotos}')),
      );
      return;
    }

    if (rawTotal.isNotEmpty && (quantity == null || quantity <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr.totalNumberOfAsset)),
      );
      return;
    }

    final category = (values['type'] ?? 'other').trim();
    context.read<FixedAssetsRegisterBranchAssetCubit>().submit(
      name: name,
      category: category.isEmpty ? 'other' : category,
      assetImagePath: assetImagePath,
      invoiceImagePath: invoiceImagePath,
      assignedZoneId: assignedZoneId.isEmpty ? null : assignedZoneId,
      assetTypeId: assetTypeId.isEmpty ? null : assetTypeId,
      quantity: quantity,
      condition: condition,
      closeAfterSuccess: closeAfterSuccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<
      FixedAssetsRegisterBranchAssetCubit,
      bool
    >((c) => c.state is FixedAssetsRegisterBranchAssetLoading);

    return Container(
      padding: EdgeInsets.only(
        top: 16.r,
        bottom: 24.r,
        left: 20.r,
        right: 20.r,
      ),
      decoration: BoxDecoration(
        color: context.customColor.reversedTextColor,
        border: Border(top: BorderSide(color: context.customColor.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: AppButton(
              onClick: () {
                if (!isLoading) _submit(context, closeAfterSuccess: false);
              },
              text: context.tr.saveAndAdd,
              enabled: !isLoading,
              isTransparent: true,
              borderColor: context.customColor.border,
              icon: AppSvg(
                assetName: AppAssets.bookCheck,
                width: 20.r,
                height: 20.r,
                colorFilter: ColorFilter.mode(
                  context.customColor.text1,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          12.horizontalSpace,
          Expanded(
            flex: 3,
            child: AppButton(
              onClick: () {
                if (!isLoading) _submit(context, closeAfterSuccess: true);
              },
              text: context.tr.completeAndSend,
              enabled: !isLoading,
              icon: AppSvg(
                assetName: AppAssets.arrowNorthEastSvg,
                width: 20.r,
                height: 20.r,
                colorFilter: ColorFilter.mode(
                  context.customColor.reversedTextColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
