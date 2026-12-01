import 'package:assab/core/constants/app_assets.dart';
import 'package:assab/core/cubits/choose_item/choose_item_cubit.dart';
import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/extensions/build_context_extensions.dart';
import 'package:assab/core/extensions/number_extensions.dart';
import 'package:assab/core/styles/app_styles.dart';
import 'package:assab/core/widgets/app_gesture_detector_button.dart';
import 'package:assab/core/widgets/app_svg.dart';
import 'package:assab/core/widgets/button_text_icon.dart';
import 'package:assab/core/widgets/container_custom_text_field.dart';
import 'package:assab/core/widgets/custom_dropdown.dart';
import 'package:assab/core/widgets/custom_text_field.dart';
import 'package:assab/core/widgets/label_text_field.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_types_response.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_zones_response.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_get_zone_and_type/fixed_assets_get_zone_and_type_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../cubit/initial_audit_zones_cubit.dart';

class InitialAuditCountAssetsWidget extends StatefulWidget {
  final Future<String?> Function(ImageSource source, String fieldName)?
  onPickEvidence;

  const InitialAuditCountAssetsWidget({super.key, this.onPickEvidence});

  @override
  State<InitialAuditCountAssetsWidget> createState() =>
      _InitialAuditCountAssetsWidgetState();
}

class _InitialAuditCountAssetsWidgetState
    extends State<InitialAuditCountAssetsWidget> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _totalController = TextEditingController();
  List<FixedAssetsTypeData> _types = [];

  @override
  void dispose() {
    _nameController.dispose();
    _totalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<FixedAssetsGetZoneAndTypeCubit, FixedAssetsGetZoneAndTypeState>(
          listener: (context, state) {
            if (state is FixedAssetsGetTypesSuccess) {
              setState(() => _types = state.types.types);
            }
          },
        ),
        BlocListener<InitialAuditZonesCubit, InitialAuditZonesState>(
          listenWhen: (previous, current) => previous.inventory != current.inventory,
          listener: (context, state) {
            final validation = context.read<ValidationCubit>();
            final selected = validation.state.fieldsValue['assignedZoneId'];
            final zones = state.inventory?.zones;
            if (selected != null && selected.isNotEmpty && zones != null &&
                !zones.any((zone) => zone.id == selected)) {
              validation.validateFieldAndStoreValue(fieldName: 'assignedZoneId', value: '', isValid: false);
            }
          },
        ),
        BlocListener<
          FixedAssetsRegisterBranchAssetCubit,
          FixedAssetsRegisterBranchAssetState
        >(
          listener: (context, state) {
            if (state is FixedAssetsRegisterBranchAssetSuccess &&
                !state.closeAfterSuccess) {
              _nameController.clear();
              _totalController.clear();
            }
          },
        ),
      ],
      child: Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 13.r, vertical: 17.r),
      decoration: BoxDecoration(
        color: context.customColor.text2,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.customColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSvg(
                assetName: AppAssets.assetCoinSvg,
                width: 20.r,
                height: 20.r,
              ),
              8.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr.countAssets,
                      style: AppStyles.s14W600.copyWith(
                        color: context.customColor.text1,
                      ),
                    ),
                    4.verticalSpace,
                    Text(
                      context.tr.clickOnAddButtonToGetStarted,
                      style: AppStyles.s13W400.copyWith(
                        color: context.customColor.text3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          12.verticalSpace,
          Container(
            padding: EdgeInsets.all(17.r),
            decoration: BoxDecoration(
              color: context.customColor.reversedTextColor,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: context.customColor.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ContainerCustomTextField(
                  label: context.tr.name,
                  backgroundColor: Colors.transparent,
                  borderRadius: BorderRadius.circular(16.r),
                  padding: EdgeInsets.symmetric(
                    horizontal: 17.r,
                    vertical: 14.r,
                  ),
                  child: CustomTextField(
                    controller: _nameController,
                    hintText: 'e.g Coffee Machine',
                    onChanged: (value) {
                      context
                          .read<ValidationCubit>()
                          .validateFieldAndStoreValue(
                            fieldName: 'name',
                            value: value,
                            isValid: value.isNotEmpty,
                          );
                    },
                  ),
                ),
                16.verticalSpace,
                ContainerCustomTextField(
                  label: context.tr.totalNumberOfAsset,
                  backgroundColor: Colors.transparent,
                  borderRadius: BorderRadius.circular(16.r),
                  padding: EdgeInsets.symmetric(
                    horizontal: 17.r,
                    vertical: 14.r,
                  ),
                  child: CustomTextField(
                    controller: _totalController,
                    hintText: '0',
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      final parsed = int.tryParse(value.trim());
                      context
                          .read<ValidationCubit>()
                          .validateFieldAndStoreValue(
                            fieldName: 'totalAssets',
                            value: value,
                            isValid: parsed != null && parsed > 0,
                          );
                    },
                  ),
                ),
                16.verticalSpace,
                Row(
                  children: [
                    Expanded(child: _buildZoneDropdown(context)),
                    12.horizontalSpace,
                    Expanded(child: _buildTypeDropdown(context)),
                  ],
                ),
                16.verticalSpace,
                _buildPhotoSection(context),
                16.verticalSpace,
                _buildStatusDropdown(context),
              ],
            ),
          ),
          16.verticalSpace,
          ButtonTextIcon(
            onTap: () {},
            label: context.tr.addAssetNumber('2'),
            icon: AppSvg(
              assetName: AppAssets.add,
              width: 14.r,
              height: 14.r,
              colorFilter: ColorFilter.mode(
                context.theme.primaryColor,
                BlendMode.srcIn,
              ),
            ),
            isTransparent: false,
            backgroundColor: context.theme.primaryColor.withOpacity(0.07),
            borderColor: context.customColor.border,
            textColor: context.theme.primaryColor,
            padding: EdgeInsets.symmetric(horizontal: 13.r, vertical: 9.r),
            borderRadius: BorderRadius.circular(100.r),
            textStyle: AppStyles.s12W500.copyWith(
              color: context.theme.primaryColor,
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildZoneDropdown(BuildContext context) {
    final zones = context.select((InitialAuditZonesCubit cubit) => cubit.state.inventory?.zones) ?? [];
    final id = context.select((ValidationCubit cubit) => cubit.state.fieldsValue['assignedZoneId']);
    final selected = zones.where((zone) => zone.id == id).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabelTextField(text: context.tr.zone),
        CustomDropdown<FixedAssetsZoneData>(
          items: zones,
          initialValue: selected,
          hint: context.tr.choose,
          displayTextBuilder: (val) => val?.name ?? context.tr.choose,
          itemBuilder: (ctx, item, isSelected) => Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.r, vertical: 10.r),
            child: Text(
              item.name,
              style: AppStyles.s14W400.copyWith(
                color: isSelected
                    ? ctx.theme.primaryColor
                    : ctx.customColor.text1,
              ),
            ),
          ),
          onChanged: (val) {
            context.read<ValidationCubit>().validateFieldAndStoreValue(
              fieldName: 'assignedZoneId',
              value: val.id,
              isValid: true,
            );
          },
        ),
      ],
    );
  }

  Widget _buildTypeDropdown(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabelTextField(text: context.tr.type),
        CustomDropdown<FixedAssetsTypeData>(
          items: _types,
          hint: context.tr.choose,
          itemBuilder: (ctx, item, isSelected) => Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.r, vertical: 10.r),
            child: Text(
              item.name,
              style: AppStyles.s14W400.copyWith(
                color: isSelected
                    ? ctx.theme.primaryColor
                    : ctx.customColor.text1,
              ),
            ),
          ),
          onChanged: (val) {
            final vc = context.read<ValidationCubit>();
            vc.validateFieldAndStoreValue(
              fieldName: 'assetTypeId',
              value: val.id,
              isValid: true,
            );
            vc.validateFieldAndStoreValue(
              fieldName: 'type',
              value: val.name,
              isValid: true,
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatusDropdown(BuildContext context) {
    final labels = {
      'excellent': context.tr.excellent,
      'maintenance': context.tr.maintenance,
      'problem': context.tr.problem,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabelTextField(text: context.tr.status),
        CustomDropdown<String>(
          items: labels.keys.toList(),
          hint: context.tr.choose,
          displayTextBuilder: (value) => labels[value] ?? context.tr.choose,
          itemBuilder: (ctx, item, isSelected) => Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.r, vertical: 10.r),
            child: Text(
              labels[item]!,
              style: AppStyles.s14W400.copyWith(
                color: isSelected
                    ? ctx.theme.primaryColor
                    : ctx.customColor.text1,
              ),
            ),
          ),
          onChanged: (val) {
            context.read<ChooseItemCubit>().selectItem(labels.keys.toList().indexOf(val));
            context.read<ValidationCubit>().validateFieldAndStoreValue(
              fieldName: 'status',
              value: val,
              isValid: true,
            );
          },
        ),
      ],
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    final fields = context.watch<ValidationCubit>().state.fieldsValue;
    final assetPath = (fields['assetImagePath'] ?? '').trim();
    final invoicePath = (fields['invoiceImagePath'] ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LabelTextField(text: context.tr.documentationPhotos),
        4.verticalSpace,
        Text(
          'Asset Photo',
          style: AppStyles.s12W500.copyWith(color: context.customColor.text3),
        ),
        6.verticalSpace,
        Row(
          children: [
            Expanded(
              child: _buildPhotoUploadBtn(
                context,
                key: const Key('asset_camera_btn'),
                icon: AppAssets.cameraConfig,
                label: context.tr.newPhoto,
                onTap: () => _pickEvidence(
                  context,
                  fieldName: 'assetImagePath',
                  source: ImageSource.camera,
                ),
              ),
            ),
            16.horizontalSpace,
            Expanded(
              child: _buildPhotoUploadBtn(
                context,
                key: const Key('asset_gallery_btn'),
                icon: AppAssets.galleryConfig,
                label: context.tr.fromFiles,
                onTap: () => _pickEvidence(
                  context,
                  fieldName: 'assetImagePath',
                  source: ImageSource.gallery,
                ),
              ),
            ),
          ],
        ),
        if (assetPath.isNotEmpty) ...[
          6.verticalSpace,
          Text(
            assetPath.split('/').last.split('\\').last,
            style: AppStyles.s12W400.copyWith(color: context.theme.primaryColor),
          ),
        ],
        14.verticalSpace,
        Text(
          'Invoice Evidence',
          style: AppStyles.s12W500.copyWith(color: context.customColor.text3),
        ),
        6.verticalSpace,
        Row(
          children: [
            Expanded(
              child: _buildPhotoUploadBtn(
                context,
                key: const Key('invoice_camera_btn'),
                icon: AppAssets.cameraConfig,
                label: context.tr.newPhoto,
                onTap: () => _pickEvidence(
                  context,
                  fieldName: 'invoiceImagePath',
                  source: ImageSource.camera,
                ),
              ),
            ),
            16.horizontalSpace,
            Expanded(
              child: _buildPhotoUploadBtn(
                context,
                key: const Key('invoice_gallery_btn'),
                icon: AppAssets.galleryConfig,
                label: context.tr.fromFiles,
                onTap: () => _pickEvidence(
                  context,
                  fieldName: 'invoiceImagePath',
                  source: ImageSource.gallery,
                ),
              ),
            ),
          ],
        ),
        if (invoicePath.isNotEmpty) ...[
          6.verticalSpace,
          Text(
            invoicePath.split('/').last.split('\\').last,
            style: AppStyles.s12W400.copyWith(color: context.theme.primaryColor),
          ),
        ],
      ],
    );
  }

  Future<void> _pickEvidence(
    BuildContext context, {
    required String fieldName,
    required ImageSource source,
  }) async {
    String? path;
    if (widget.onPickEvidence != null) {
      path = await widget.onPickEvidence!(source, fieldName);
    } else {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source);
      path = picked?.path;
    }
    if (path == null || path.trim().isEmpty || !context.mounted) return;
    context.read<ValidationCubit>().validateFieldAndStoreValue(
      fieldName: fieldName,
      value: path,
      isValid: true,
    );
  }

  Widget _buildPhotoUploadBtn(
    BuildContext context, {
    Key? key,
    required String icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return AppGestureDetectorButton(
      key: key,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 17.r),
        decoration: BoxDecoration(
          color: context.theme.primaryColor.withOpacity(0.04),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: context.customColor.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppSvg(
              assetName: icon,
              width: 16.r,
              height: 16.r,
              colorFilter: ColorFilter.mode(
                context.customColor.text1,
                BlendMode.srcIn,
              ),
            ),
            8.horizontalSpace,
            Text(
              label,
              style: AppStyles.s14W500.copyWith(
                color: context.customColor.text1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
