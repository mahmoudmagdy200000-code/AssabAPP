import 'package:assab/core/constants/app_assets.dart';
import 'package:assab/core/errors/api_failure.dart';
import 'package:assab/core/extensions/build_context_extensions.dart';
import 'package:assab/core/extensions/number_extensions.dart';
import 'package:assab/core/styles/app_styles.dart';
import 'package:assab/core/widgets/app_svg.dart';
import 'package:assab/core/widgets/button_text_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/fixed_assets_zones_response.dart';
import '../cubit/initial_audit_zones_cubit.dart';

class InitialAuditZoneSetupWidget extends StatefulWidget {
  const InitialAuditZoneSetupWidget({super.key});

  @override
  State<InitialAuditZoneSetupWidget> createState() => _InitialAuditZoneSetupState();
}

class _InitialAuditZoneSetupState extends State<InitialAuditZoneSetupWidget> {
  bool _expanded = true;

  Future<void> _showEditor([FixedAssetsZoneData? zone]) async {
    final form = GlobalKey<FormState>();
    var value = zone?.name ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(zone == null ? context.tr.addNewZone : context.tr.editAuditZone),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: 255,
            decoration: InputDecoration(labelText: context.tr.zoneName),
            onChanged: (input) => value = input,
            validator: (input) => (input ?? '').trim().isEmpty
                ? context.tr.auditZoneNameRequired
                : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr.cancel)),
          TextButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, value.trim());
            },
            child: Text(context.tr.save),
          ),
        ],
      ),
    );
    if (!mounted || name == null) return;
    await context.read<InitialAuditZonesCubit>().save(name, zoneId: zone?.id, onResult: _notifyResult);
  }

  Future<void> _confirmDeletion(FixedAssetsZoneData zone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr.deleteAuditZone),
        content: Text('${context.tr.deleteAuditZoneConfirm}\n${zone.name}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(context.tr.delete)),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await context.read<InitialAuditZonesCubit>().delete(
      zone.id,
      (failure) => _notifyResult(failure, deleting: true),
    );
  }

  void _notifyResult(ApiFailure? failure, {bool deleting = false}) {
    if (!mounted) return;
    final message = switch (failure?.statusCode) {
      null => deleting ? context.tr.auditZoneDeleted : context.tr.auditZoneSaved,
      409 => context.tr.auditZoneInUse,
      422 => context.tr.auditZoneDuplicateName,
      _ => context.tr.auditZoneChangeFailed,
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InitialAuditZonesCubit>().state;
    final zones = state.inventory?.zones;
    return Container(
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
              AppSvg(assetName: AppAssets.branch, width: 20.r, height: 20.r),
              8.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr.zoneSetup, style: AppStyles.s14W600.copyWith(color: context.customColor.text1)),
                    if (zones != null) ...[
                      4.verticalSpace,
                      Text(
                        context.tr.youCurrentlyHaveNZonesAdded(zones.length.toString()),
                        style: AppStyles.s13W400.copyWith(color: context.customColor.text3),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                width: 40.r,
                height: 40.r,
                child: IconButton.outlined(
                  padding: EdgeInsets.zero,
                  tooltip: _expanded ? context.tr.collapseAuditZones : context.tr.expandAuditZones,
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: IconButton.styleFrom(
                    backgroundColor: context.customColor.reversedTextColor,
                    side: BorderSide(color: context.customColor.border),
                  ),
                  icon: Icon(
                    _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 20.r,
                    color: context.customColor.text1,
                  ),
                ),
              ),
            ],
          ),
          if (_expanded) ...[
            if (state.busy) ...[
              8.verticalSpace,
              const LinearProgressIndicator(),
            ],
            if (state.loadFailed) ...[
              8.verticalSpace,
              Text(context.tr.auditZonesLoadFailed, style: AppStyles.s12W500.copyWith(color: context.customColor.error)),
              TextButton(
                onPressed: state.busy ? null : context.read<InitialAuditZonesCubit>().refresh,
                child: Text(context.tr.retry),
              ),
            ],
            if (zones != null) ...[
              12.verticalSpace,
              for (final zone in zones) ...[
                _zoneRow(context, zone, busy: state.busy),
                4.verticalSpace,
              ],
              8.verticalSpace,
              ButtonTextIcon(
                onTap: () {
                  if (!state.busy) _showEditor();
                },
                label: context.tr.addNewZone,
                icon: AppSvg(
                  assetName: AppAssets.add,
                  width: 14.r,
                  height: 14.r,
                  colorFilter: ColorFilter.mode(context.theme.primaryColor, BlendMode.srcIn),
                ),
                isTransparent: false,
                backgroundColor: context.theme.primaryColor.withValues(alpha: .07),
                borderColor: context.customColor.border,
                textColor: context.theme.primaryColor,
                padding: EdgeInsets.symmetric(horizontal: 13.r, vertical: 9.r),
                borderRadius: BorderRadius.circular(100.r),
                textStyle: AppStyles.s12W500.copyWith(color: context.theme.primaryColor),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _zoneRow(BuildContext context, FixedAssetsZoneData zone, {required bool busy}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 13.r, vertical: 9.r),
      decoration: BoxDecoration(
        color: context.customColor.reversedTextColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.customColor.border),
      ),
      child: Row(
        children: [
          Flexible(
            flex: 5,
            child: Text(
              zone.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppStyles.s12W400.copyWith(color: context.customColor.text3),
            ),
          ),
          8.horizontalSpace,
          const Expanded(child: Divider(height: 1)),
          8.horizontalSpace,
          Text(
            context.tr.assetsCount(zone.assetCount?.toString() ?? '—'),
            style: AppStyles.s12W500.copyWith(color: context.customColor.text1),
          ),
          8.horizontalSpace,
          if (zone.assetCount == 0) ...[
            _iconButton(context, AppAssets.trashSvg, '${context.tr.deleteAuditZone} · ${zone.name}',
                busy ? null : () => _confirmDeletion(zone)),
            8.horizontalSpace,
          ],
          _iconButton(context, AppAssets.edit, '${context.tr.editAuditZone} · ${zone.name}',
              busy ? null : () => _showEditor(zone)),
        ],
      ),
    );
  }

  Widget _iconButton(BuildContext context, String asset, String label, VoidCallback? onPressed) {
    return SizedBox(
      width: 30.r,
      height: 30.r,
      child: IconButton.outlined(
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: context.customColor.text2,
          side: BorderSide(color: context.customColor.border),
        ),
        icon: AppSvg(assetName: asset, width: 12.r, height: 12.r),
      ),
    );
  }
}
