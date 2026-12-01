import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/features/brand_owner_tools/data/models/fixed_asset_incident.dart';
import 'package:assab/features/brand_owner_tools/presentation/widgets/fixed_asset_incident_panel.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_active_handover_approve_zone_request.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/fixed_asset_evidence.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => getIt.reset());

  test(
    'handover carries the selected incident and never supplies an amount',
    () {
      const report = FixedAssetsActiveHandoverApproveZoneAssetRequest(
        assetId: 'asset',
        recipientInspection: 'problem',
        incidentKind: 'damage',
        incidentId: 'incident',
        incidentPreviousId: 'previous',
      );
      final fields = Map<String, String>.fromEntries(report.toFieldEntries());
      expect(fields['items[asset][incidentKind]'], 'damage');
      expect(fields['items[asset][incidentId]'], 'incident');
      expect(fields['items[asset][incidentPreviousId]'], 'previous');
      expect(fields.keys.any((key) => key.contains('amount')), isFalse);
    },
  );

  testWidgets(
    'Arabic owner decision uses documented value and submits only the decision and reason',
    (tester) async {
      RequestOptions? captured;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              captured = request;
              handler.resolve(
                Response<void>(requestOptions: request, statusCode: 200),
              );
            },
          ),
        );
      getIt.registerSingleton<Dio>(dio);
      var refreshed = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: FixedAssetIncidentPanel(
              incident: const FixedAssetIncident(
                kind: 'damage',
                reportReason: 'موثق',
                canCharge: true,
                originalHalalas: 12345,
                bookHalalas: 7000,
                employee: 'سعد',
              ),
              source: 'modification',
              reportId: 'report',
              onDecision: () => refreshed = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('123.45 SAR'), findsOneWidget);
      expect(find.textContaining('70.00 SAR'), findsOneWidget);
      expect(find.text('تحميل مديونية'), findsOneWidget);
      expect(find.text('خصم من الراتب'), findsNothing);
      await tester.enterText(find.byType(TextField), 'تلف موثق');
      await tester.tap(find.text('تحميل مديونية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();
      expect(
        captured?.path,
        'brand-owner/fixed-assets/requests/modification/report/incident-decision',
      );
      expect(captured?.data, {'decision': 'charge', 'reason': 'تلف موثق'});
      expect(refreshed, isTrue);
    },
  );

  testWidgets('evidence shows loading, failure, retry and empty states', (
    tester,
  ) async {
    var calls = 0;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            expect(
              request.path,
              'brand-owner/fixed-assets/requests/modification/report/evidence',
            );
            if (++calls == 1) {
              handler.reject(DioException(requestOptions: request));
            } else {
              handler.resolve(
                Response<List<int>>(requestOptions: request, data: []),
              );
            }
          },
        ),
      );
    getIt.registerSingleton<Dio>(dio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FixedAssetEvidence(
            apiPath:
                'https://example.test/api/brand-owner/fixed-assets/requests/modification/report/evidence',
          ),
        ),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Could not load evidence. Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No attachment'), findsOneWidget);
    expect(calls, 2);
  });
}
