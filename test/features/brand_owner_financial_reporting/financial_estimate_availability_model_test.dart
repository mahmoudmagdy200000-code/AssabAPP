import 'package:assab/features/brand_owner_financial_reporting/data/models/price_simulator_item_info_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/price_simulator_simulation_result_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/profit_and_loss_statement_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/sales_channel_analysis_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/sales_channel_level2_model.dart';
import 'package:assab/features/brand_owner_financial_reporting/data/models/smart_comparison_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('financial estimate availability', () {
    test('P&L preserves unavailable status and nullable derived values', () {
      final model = ProfitAndLossStatementModel.fromJson({
        'data': {
          'summary': {
            'total_revenue': 800,
            'total_expenses': 100,
            'net_profit': null,
            'profit_margin_percentage': null,
            'is_profit': false,
            'cogs_status': 'unavailable',
            'cogs_unavailable_reason': 'coverage incomplete',
          },
          'chart': {
            'turnover_total': 800,
            'direct_cost_total': null,
            'gross_profit': null,
            'grand_total_cost': null,
            'profitability_amount': null,
            'g_and_a_expenses': 100,
            'other_income_expenses': 0,
            'net_profit_and_loss': null,
          },
        },
      });

      expect(model.summary.cogsStatus, 'unavailable');
      expect(model.summary.cogsUnavailableReason, 'coverage incomplete');
      expect(model.summary.netProfit, isNull);
      expect(model.chart.directCostTotal, isNull);
      expect(model.chart.grossProfit, isNull);
      expect(model.chart.grandTotalCost, isNull);
      expect(model.chart.profitabilityAmount, isNull);
      expect(model.chart.netProfitAndLoss, isNull);
    });

    test('Sales Channel Analysis preserves nullable profitability values', () {
      final model = SalesChannelAnalysisModel.fromJson({
        'data': {
          'summary': {
            'total_sales': 800,
            'total_profitability': null,
            'total_profitability_percentage': null,
            'net_profit_percentage': null,
            'profit_margin_percentage': null,
            'cogs_status': 'unavailable',
          },
          'chart_data': const <String, dynamic>{},
        },
      });

      expect(model.summary.cogsStatus, 'unavailable');
      expect(model.summary.totalSales, 800);
      expect(model.summary.totalProfitability, isNull);
      expect(model.summary.totalProfitabilityPercentage, isNull);
      expect(model.summary.netProfitPercentage, isNull);
      expect(model.summary.profitMarginPercentage, isNull);
    });

    test('Smart Comparison preserves nullable profitability values', () {
      final model = SmartComparisonModel.fromJson({
        'data': {
          'summary': {
            'total_sales': 800,
            'total_profitability': null,
            'total_profitability_percentage': null,
            'net_profit_percentage': null,
            'profit_margin_percentage': null,
            'cogs_status': 'unavailable',
          },
          'chart_data': const <String, dynamic>{},
        },
      });

      expect(model.summary.cogsStatus, 'unavailable');
      expect(model.summary.totalProfitability, isNull);
      expect(model.summary.totalProfitabilityPercentage, isNull);
      expect(model.summary.netProfitPercentage, isNull);
      expect(model.summary.profitMarginPercentage, isNull);
    });

    test('legacy absent profitability keys retain their zero defaults', () {
      final model = SalesChannelAnalysisSummaryModel.fromJson(const {
        'total_sales': 800,
      });

      expect(model.totalProfitability, 0);
      expect(model.totalProfitabilityPercentage, 0);
      expect(model.netProfitPercentage, 0);
      expect(model.profitMarginPercentage, 0);
    });

    test('level-two explicit null profitability stays unavailable', () {
      final model = SalesChannelLevel2ItemModel.fromJson(const {
        'id': 'delivery',
        'profitability_amount': null,
      });

      expect(model.profitabilityAmount, isNull);
    });

    test('price simulator models preserve 47.25 cost, -1.25 loss, and invoice provenance', () {
      final itemInfo = PriceSimulatorItemInfoModel.fromJson(const {
        'item_id': 'item-1',
        'item_name': 'Beef Burger',
        'current_selling_price': 46.0,
        'production_cost': 47.25,
        'production_cost_is_estimated': false,
        'production_cost_source': 'latest_approved_invoice_cost',
        'current_monthly_sales': 10,
        'current_monthly_sales_basis': 'branch_item_quantity_proxy',
        'expected_growth_percentage': 5.0,
      });

      expect(itemInfo.currentSellingPrice, 46.0);
      expect(itemInfo.productionCost, 47.25);
      expect(itemInfo.productionCostIsEstimated, isFalse);
      expect(itemInfo.productionCostSource, 'latest_approved_invoice_cost');

      final sim = PriceSimulatorSimulationResultModel.fromJson(const {
        'new_price': 46.0,
        'expected_sales': 10,
        'expected_sales_change_percentage': 0.0,
        'new_unit_profit': -1.25,
        'new_unit_profit_change_percentage': 0.0,
        'new_monthly_profit': -12.5,
        'profit_change': 0.0,
        'profit_change_percentage': 0.0,
        'date': '2026-12-06T00:00:00.000Z',
        'branch_name': 'Riyadh Branch',
        'item_name': 'Beef Burger',
        'current_selling_price': 46.0,
        'production_cost': 47.25,
        'production_cost_is_estimated': false,
        'production_cost_source': 'latest_approved_invoice_cost',
        'current_monthly_sales': 10,
        'current_monthly_sales_basis': 'branch_item_quantity_proxy',
        'expected_growth_percentage': 0.0,
      });

      expect(sim.productionCost, 47.25);
      expect(sim.newUnitProfit, -1.25);
      expect(sim.newMonthlyProfit, -12.5);
      expect(sim.productionCostSource, 'latest_approved_invoice_cost');
    });
  });
}
