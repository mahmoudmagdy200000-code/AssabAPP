import 'package:assab/core/cubits/choose_item/choose_item_cubit.dart';
import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/services/realtime_service/realtime_service.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/fixed_assets/data/data_source/fixed_assets_remote_data_source.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_zones_response.dart';
import 'package:assab/features/fixed_assets/data/repositories/fixed_assets_repository.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_get_zone_and_type/fixed_assets_get_zone_and_type_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/initial_audit_zones_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/initial_audit_count_assets_widget.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/initial_audit_count_progress_widget.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/initial_audit_zone_setup_widget.dart';
import 'package:assab/generated/l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _ZoneStubRealtimeService implements RealtimeService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ZoneStubDataSource implements FixedAssetsRemoteDataSource {
  List<FixedAssetsZoneData> zones = [
    FixedAssetsZoneData(id: 'z-1', name: 'Kitchen', assetCount: 2),
    FixedAssetsZoneData(id: 'z-2', name: 'Empty Storage', assetCount: 0),
  ];
  InitialAuditAssetCounts counts = const InitialAuditAssetCounts(
    recorded: 2,
    excellent: 1,
    maintenance: 1,
    problem: 0,
  );
  int? nextDeleteStatus;
  int? nextCreateStatus;
  int getCalls = 0;

  @override
  Future<FixedAssetsZonesResponse> getZonesAssets() async {
    getCalls++;
    return FixedAssetsZonesResponse(zones: List.of(zones), assetCounts: counts);
  }

  @override
  Future<void> createZone(Map<String, dynamic> body) async {
    if (nextCreateStatus != null) {
      final code = nextCreateStatus!;
      nextCreateStatus = null;
      throw DioException(
        requestOptions: RequestOptions(path: '/zones'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/zones'),
          statusCode: code,
          data: {'message': 'Duplicate'},
        ),
      );
    }
    zones.add(FixedAssetsZoneData(id: 'z-3', name: body['name'] as String, assetCount: 0));
  }

  @override
  Future<void> renameZone(String zoneId, Map<String, dynamic> body) async {
    zones = zones
        .map((z) => z.id == zoneId
            ? FixedAssetsZoneData(id: z.id, name: body['name'] as String, assetCount: z.assetCount)
            : z)
        .toList();
  }

  @override
  Future<void> deleteZone(String zoneId) async {
    if (nextDeleteStatus != null) {
      final code = nextDeleteStatus!;
      nextDeleteStatus = null;
      throw DioException(
        requestOptions: RequestOptions(path: '/zones/$zoneId'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/zones/$zoneId'),
          statusCode: code,
          data: {'message': 'In use'},
        ),
      );
    }
    zones.removeWhere((z) => z.id == zoneId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('InitialAuditZoneSetupWidget lifecycle, expand/collapse, counts, and selector refresh', (tester) async {
    final ds = _ZoneStubDataSource();
    final repo = FixedAssetsRepository(ds, _ZoneStubRealtimeService());
    final zonesCubit = InitialAuditZonesCubit(repo);
    final validationCubit = ValidationCubit(requiredFields: {'name', 'assetImagePath', 'invoiceImagePath'});
    final typeCubit = FixedAssetsGetZoneAndTypeCubit(repo);
    final regCubit = FixedAssetsRegisterBranchAssetCubit(repo);

    await tester.pumpWidget(
      AppResponsiveBuilder(
        builder: (_) => MaterialApp(
          navigatorKey: NavigationService.I.navigatorKey,
          theme: AppTheme.light,
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.delegate.supportedLocales,
          locale: const Locale('en'),
          home: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: zonesCubit),
              BlocProvider.value(value: validationCubit),
              BlocProvider(create: (_) => ChooseItemCubit()),
              BlocProvider.value(value: typeCubit),
              BlocProvider.value(value: regCubit),
            ],
            child: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    InitialAuditZoneSetupWidget(),
                    InitialAuditCountAssetsWidget(),
                    InitialAuditCountProgressWidget(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await zonesCubit.refresh();
    await tester.pumpAndSettle();

    final tr = S.of(tester.element(find.byType(InitialAuditZoneSetupWidget)));
    expect(find.text(tr.youCurrentlyHaveNZonesAdded('2')), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Empty Storage'), findsOneWidget);
    expect(find.text(tr.assetsCount('2')), findsOneWidget);
    expect(find.text(tr.assetsCount('0')), findsOneWidget);

    // Delete icon only shown for Empty Storage (assetCount == 0), Edit shown for both.
    expect(find.byTooltip('${tr.deleteAuditZone} · Empty Storage'), findsOneWidget);
    expect(find.byTooltip('${tr.deleteAuditZone} · Kitchen'), findsNothing);
    expect(find.byTooltip('${tr.editAuditZone} · Kitchen'), findsOneWidget);

    // Collapse & Expand.
    await tester.tap(find.byTooltip(tr.collapseAuditZones));
    await tester.pumpAndSettle();
    expect(find.text('Kitchen'), findsNothing);
    await tester.tap(find.byTooltip(tr.expandAuditZones));
    await tester.pumpAndSettle();
    expect(find.text('Kitchen'), findsOneWidget);

    // Add Zone.
    await tester.tap(find.text(tr.addNewZone));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'Patio',
    );
    await tester.tap(find.text(tr.save));
    await tester.pumpAndSettle();
    expect(find.text('Patio'), findsOneWidget);
    expect(find.text(tr.youCurrentlyHaveNZonesAdded('3')), findsOneWidget);

    // Select Patio in dropdown, then rename Patio -> Terrace, verify dropdown updates.
    validationCubit.validateFieldAndStoreValue(fieldName: 'assignedZoneId', value: 'z-3', isValid: true);
    await tester.pumpAndSettle();
    expect(find.text('Patio'), findsWidgets);

    await tester.tap(find.byTooltip('${tr.editAuditZone} · Patio'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'Terrace',
    );
    await tester.tap(find.text(tr.save));
    await tester.pumpAndSettle();
    expect(find.text('Terrace'), findsWidgets);

    // Delete Terrace -> removed and assignedZoneId cleared.
    await tester.tap(find.byTooltip('${tr.deleteAuditZone} · Terrace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.delete));
    await tester.pumpAndSettle();
    expect(find.text('Terrace'), findsNothing);
    expect(validationCubit.state.fieldsValue['assignedZoneId'], '');

    // 409 Conflict on delete shows auditZoneInUse.
    ScaffoldMessenger.of(tester.element(find.byType(InitialAuditZoneSetupWidget))).clearSnackBars();
    await tester.pumpAndSettle();
    ds.nextDeleteStatus = 409;
    await tester.tap(find.byTooltip('${tr.deleteAuditZone} · Empty Storage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.delete));
    await tester.pumpAndSettle();
    expect(find.text(tr.auditZoneInUse), findsOneWidget);

    // 422 Duplicate on create shows auditZoneDuplicateName.
    ScaffoldMessenger.of(tester.element(find.byType(InitialAuditZoneSetupWidget))).clearSnackBars();
    await tester.pumpAndSettle();
    ds.nextCreateStatus = 422;
    await tester.tap(find.text(tr.addNewZone));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'Kitchen',
    );
    await tester.tap(find.text(tr.save));
    await tester.pumpAndSettle();
    expect(find.text(tr.auditZoneDuplicateName), findsOneWidget);

    await zonesCubit.close();
    await validationCubit.close();
    await typeCubit.close();
    await regCubit.close();
  });
}
