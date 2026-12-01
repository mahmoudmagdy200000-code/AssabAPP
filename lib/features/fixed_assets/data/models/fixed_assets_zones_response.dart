class FixedAssetsZonesResponse {
  final List<FixedAssetsZoneData> zones;
  final InitialAuditAssetCounts? assetCounts;

  FixedAssetsZonesResponse({required this.zones, this.assetCounts});

  factory FixedAssetsZonesResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    final counts = data['assetCounts'] as Map<String, dynamic>?;
    return FixedAssetsZonesResponse(
      zones: (data['data'] as List<dynamic>)
          .map((zone) => FixedAssetsZoneData.fromJson(zone as Map<String, dynamic>))
          .toList(),
      assetCounts: counts == null ? null : InitialAuditAssetCounts.fromJson(counts),
    );
  }
}

class FixedAssetsZoneData {
  final String id;
  final String name;
  final int? assetCount;

  FixedAssetsZoneData({required this.id, required this.name, this.assetCount});

  factory FixedAssetsZoneData.fromJson(Map<String, dynamic> json) {
    return FixedAssetsZoneData(
      id: json['id'] as String,
      name: json['name'] as String,
      assetCount: (json['assetCount'] as num?)?.toInt(),
    );
  }
}

class InitialAuditAssetCounts {
  final int recorded;
  final int excellent;
  final int maintenance;
  final int problem;

  const InitialAuditAssetCounts({
    required this.recorded,
    required this.excellent,
    required this.maintenance,
    required this.problem,
  });

  factory InitialAuditAssetCounts.fromJson(Map<String, dynamic> json) =>
      InitialAuditAssetCounts(
        recorded: (json['recorded'] as num).toInt(),
        excellent: (json['excellent'] as num).toInt(),
        maintenance: (json['maintenance'] as num).toInt(),
        problem: (json['problem'] as num).toInt(),
      );
}
