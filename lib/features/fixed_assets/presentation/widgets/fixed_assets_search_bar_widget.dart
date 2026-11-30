import 'package:assab/core/widgets/custom_text_field.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/cubits/validation/validation_cubit.dart';
import '../../../../core/extensions/build_context_extensions.dart';
import '../../../../core/extensions/number_extensions.dart';
import '../../../../core/widgets/app_svg.dart';
import '../../data/models/fixed_assets_search_request.dart';
import '../../domain/enums/fixed_assets_quick_search_type.dart';
import '../../domain/enums/fixed_assets_search_type.dart';
import '../cubit/fixed_assets_search/fixed_assets_search_cubit.dart';

class FixedAssetsSearchBarWidget extends StatelessWidget {
  const FixedAssetsSearchBarWidget({super.key});

  void _onQueryChanged(BuildContext context, String value) {
    final validationCubit = context.read<ValidationCubit>();
    final trimmed = value.trim();

    validationCubit.validateFieldAndStoreValue(
      fieldName: 'searchQuery',
      value: trimmed,
      isValid: trimmed.isNotEmpty,
    );

    if (trimmed.isNotEmpty) {
      validationCubit.validateFieldAndStoreTypedValue<FixedAssetsQuickSearchType>(
        fieldName: 'quickSearchType',
        value: FixedAssetsQuickSearchType.non,
        isValid: false,
      );
      validationCubit.validateFieldAndStoreTypedValue<FixedAssetsSearchType>(
        fieldName: 'searchType',
        value: FixedAssetsSearchType.general,
        isValid: true,
      );
    }
  }

  void _submitIfHasQuery(BuildContext context) {
    final validationCubit = context.read<ValidationCubit>();
    final query = validationCubit.getFieldValue('searchQuery').trim();
    if (query.isEmpty) return;

    context.read<FixedAssetsSearchCubit>().search(
      request: FixedAssetsSearchRequest(
        searchType:
            validationCubit.getTypedValue<FixedAssetsSearchType>('searchType') ??
            FixedAssetsSearchType.general,
        zoneId: validationCubit.getFieldValue('zoneId'),
        typeId: validationCubit.getFieldValue('typeId'),
        employeeId: validationCubit.getFieldValue('responsibleId'),
        date: validationCubit.getFieldValue('date'),
        query: query,
        sortBy: validationCubit.getFieldValue('sortBy'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: context.theme.primaryColor),
      ),
      padding: EdgeInsets.symmetric(horizontal: 12.r, vertical: 14.r),
      child: Row(
        spacing: 12.w,
        children: [
          GestureDetector(
            onTap: () => _submitIfHasQuery(context),
            child: AppSvg(
              assetName: AppAssets.search,
              width: 18.r,
              colorFilter: ColorFilter.mode(
                context.customColor.text1,
                BlendMode.srcIn,
              ),
            ),
          ),
          Expanded(
            child: CustomTextField(
              onChanged: (value) => _onQueryChanged(context, value),
              hintText: context.tr.searchByName,
            ),
          ),
        ],
      ),
    );
  }
}
