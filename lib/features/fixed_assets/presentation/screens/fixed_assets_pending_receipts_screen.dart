import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/extensions/build_context_extensions.dart';
import 'package:assab/core/extensions/number_extensions.dart';
import 'package:assab/core/routing/app_route_name.dart';
import 'package:assab/core/styles/app_styles.dart';
import 'package:assab/core/widgets/app_back_button.dart';
import 'package:assab/core/widgets/app_loading_widget.dart';
import 'package:assab/features/fixed_assets/domain/strategies/fixed_assets_transfer_types_strategy.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Lists pending FR-06 asset receipts for the branch manager so they can
/// open [FixedAssetsReceiveAssetsScreen] for any pending receipt.
class FixedAssetsPendingReceiptsScreen extends StatefulWidget {
  const FixedAssetsPendingReceiptsScreen({super.key});

  @override
  State<FixedAssetsPendingReceiptsScreen> createState() =>
      _FixedAssetsPendingReceiptsScreenState();
}

class _FixedAssetsPendingReceiptsScreenState
    extends State<FixedAssetsPendingReceiptsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await getIt<Dio>().get<Map<String, dynamic>>(
        'branch-manager/fixed-assets/receive-assets',
      );
      final data = res.data?['data'];
      final raw = data is Map<String, dynamic>
          ? (data['items'] ?? data['receipts'] ?? data['data'] ?? const [])
          : (data is List ? data : const []);
      setState(() {
        _items = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : const [];
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.customColor.reversedTextColor,
      appBar: AppBar(
        backgroundColor: context.customColor.reversedTextColor,
        elevation: 0,
        leading: const Padding(
          padding: EdgeInsets.all(8.0),
          child: AppBackButton(),
        ),
        title: Text(
          context.tr.receiveAssets,
          style: AppStyles.s16W600.copyWith(color: context.customColor.text1),
        ),
      ),
      body: _loading
          ? const Center(child: AppLoadingWidget())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.r),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        12.verticalSpace,
                        ElevatedButton(onPressed: _load, child: Text(context.tr.retry)),
                      ],
                    ),
                  ),
                )
              : _items.isEmpty
                  ? Center(
                      child: Text(
                        context.tr.noRequestsYet,
                        style: AppStyles.s14W400.copyWith(
                          color: context.customColor.text4,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: EdgeInsets.all(16.r),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => 12.verticalSpace,
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final reqId = (item['requestId'] ?? item['id'] ?? '').toString();
                          final title = (item['title'] ??
                                  item['assetName'] ??
                                  item['name'] ??
                                  reqId)
                              .toString();
                          final count = item['itemsCount'] ?? item['quantity'] ?? 1;
                          final status = (item['status'] ?? 'pending').toString();
                          final typeStr = (item['type'] ?? '').toString();
                          final typeStrategy = typeStr == 'from_branch'
                              ? FromBranchTransferTypeStrategy()
                              : FromFinanceTransferTypeStrategy();
                          return InkWell(
                            borderRadius: BorderRadius.circular(14.r),
                            onTap: reqId.isEmpty
                                ? null
                                : () async {
                                    await Navigator.of(context).pushNamed(
                                      AppRouteName.fixedAssetsReceiveAssetsScreen,
                                      arguments: {
                                        'requestId': reqId,
                                        'type': typeStrategy,
                                      },
                                    );
                                    _load();
                                  },
                            child: Container(
                              padding: EdgeInsets.all(14.r),
                              decoration: BoxDecoration(
                                color: context.customColor.text2,
                                borderRadius: BorderRadius.circular(14.r),
                                border: Border.all(
                                  color: context.theme.primaryColor.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: AppStyles.s14W600.copyWith(
                                            color: context.customColor.text1,
                                          ),
                                        ),
                                        4.verticalSpace,
                                        Text(
                                          '$status · $count',
                                          style: AppStyles.s12W400.copyWith(
                                            color: context.customColor.text4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                    color: context.theme.primaryColor,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
