import '../../domain/entities/price_simulator_item_info_entity.dart';

class PriceSimulatorItemInfoModel extends PriceSimulatorItemInfoEntity {
  const PriceSimulatorItemInfoModel({
    required super.itemId,
    required super.itemName,
    required super.currentSellingPrice,
    required super.productionCost,
    required super.productionCostIsEstimated,
    required super.productionCostSource,
    required super.currentMonthlySales,
    required super.currentMonthlySalesBasis,
    required super.expectedGrowthPercentage,
  });

  factory PriceSimulatorItemInfoModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? json;

    return PriceSimulatorItemInfoModel(
      itemId: data['item_id']?.toString() ?? '',
      itemName: (data['item_name'] ?? data['itemName'])?.toString() ?? '',
      currentSellingPrice:
          (data['current_selling_price'] ?? data['currentSellingPrice'] ?? 0)
              .toDouble(),
      productionCost: (data['production_cost'] ?? data['productionCost'] ?? 0)
          .toDouble(),
      productionCostIsEstimated: data['production_cost_is_estimated'] as bool?,
      productionCostSource: data['production_cost_source']?.toString() ?? '',
      currentMonthlySales:
          (data['current_monthly_sales'] ?? data['currentMonthlySales'] ?? 0)
              .toInt(),
      currentMonthlySalesBasis:
          data['current_monthly_sales_basis']?.toString() ?? '',
      expectedGrowthPercentage:
          (data['expected_growth_percentage'] ??
                  data['expectedGrowthPercentage'] ??
                  0)
              .toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'item_name': itemName,
    'current_selling_price': currentSellingPrice,
    'production_cost': productionCost,
    'production_cost_is_estimated': productionCostIsEstimated,
    'production_cost_source': productionCostSource,
    'current_monthly_sales': currentMonthlySales,
    'current_monthly_sales_basis': currentMonthlySalesBasis,
    'expected_growth_percentage': expectedGrowthPercentage,
  };
}
