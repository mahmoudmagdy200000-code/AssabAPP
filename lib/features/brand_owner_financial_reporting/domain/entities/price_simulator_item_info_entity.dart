import 'package:equatable/equatable.dart';

class PriceSimulatorItemInfoEntity extends Equatable {
  final String itemId;
  final String itemName;
  final double currentSellingPrice;
  final double productionCost;
  final bool? productionCostIsEstimated;
  final String productionCostSource;
  final int currentMonthlySales;
  final String currentMonthlySalesBasis;
  final double expectedGrowthPercentage;

  const PriceSimulatorItemInfoEntity({
    required this.itemId,
    required this.itemName,
    required this.currentSellingPrice,
    required this.productionCost,
    this.productionCostIsEstimated,
    this.productionCostSource = '',
    required this.currentMonthlySales,
    this.currentMonthlySalesBasis = '',
    required this.expectedGrowthPercentage,
  });

  @override
  List<Object?> get props => [
    itemId,
    itemName,
    currentSellingPrice,
    productionCost,
    productionCostIsEstimated,
    productionCostSource,
    currentMonthlySales,
    currentMonthlySalesBasis,
    expectedGrowthPercentage,
  ];
}
