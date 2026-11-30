import '../../domain/stragegies/brand_owner_fixed_assets_handover_reports_status_strategy.dart';

class BrandOwnerFixedAssetsHandoverReportRequestModel {
  final String id;
  final String branchName;
  final String assetName;
  final int itemsCount;
  final BrandOwnerFixedAssetsHandoverReportsStatusStrategy status;
  final DateTime? createdAt;

  const BrandOwnerFixedAssetsHandoverReportRequestModel({
    required this.id,
    required this.branchName,
    required this.assetName,
    this.itemsCount = 1,
    required this.status,
    this.createdAt,
  });

  factory BrandOwnerFixedAssetsHandoverReportRequestModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BrandOwnerFixedAssetsHandoverReportRequestModel(
      id: json['id'],
      branchName: json['branch_name'],
      assetName: json['asset_name'],
      itemsCount: json['items_count'] as int? ?? 1,
      status: BrandOwnerFixedAssetsHandoverReportsStatusStrategy.fromStatus(
        json['status'],
      ),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
    );
  }
}
