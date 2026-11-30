import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/responsive/app_responsive.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/features/brand_owner_tools/data/models/brand_owner_fixed_assets_handover_report_details_response.dart';
import 'package:assab/features/brand_owner_tools/presentation/screens/brand_owner_handover_details_details_screen_details_view.dart';
import 'package:assab/features/brand_owner_tools/presentation/widgets/fixed_asset_incident_panel.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_modification_requests_response.dart';
import 'package:assab/features/fixed_assets/data/models/fixed_assets_modify_details_response.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/fixed_assets_modification_details_details_view.dart';
import 'package:assab/generated/l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => getIt.reset());

  testWidgets('branch manager refresh shows the recorded decision and reason', (
    tester,
  ) async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) => handler.resolve(
            Response<List<int>>(requestOptions: request, data: []),
          ),
        ),
      );
    getIt.registerSingleton<Dio>(dio);

    final pending = FixedAssetsModificationRequestsItem.fromJson({
      'id': 'report',
      'asset_name': 'Refrigerator',
      'status': 'pending',
    });
    final refreshed = FixedAssetsModificationRequestsItem.fromJson({
      'id': 'report',
      'asset_name': 'Refrigerator',
      'status': 'charge',
      'condition_status': 'pending',
      'incident_decision': 'charge',
    });
    expect(refreshed.incidentDecision, 'charge');
    expect(refreshed.status.status, pending.status.status);

    final details = FixedAssetsModifyDetailsResponse.fromJson({
      'data': {
        'status': 'charge',
        'condition_status': 'pending',
        'incident_id': 'incident-1',
        'incident': _incident('charge'),
        'asset_details': {
          'id': 'asset',
          'name': 'Refrigerator',
          'code': 'FA-1',
          'image': 'https://example.test/asset.png',
          'location': {'id': 'zone', 'name': 'Kitchen'},
          'status': 'excellent',
          'assigned_to': '',
          'age': '',
          'value': '70',
          'custody': '',
        },
        'modification_details': {
          'new_status': 'problem',
          'reason': 'Reported damage',
          'attachment': {
            'id': 'attachment',
            'file_name': 'photo.png',
            'file_type': 'image/png',
            'file_size': 10,
            'url':
                'https://example.test/api/v1/branch-manager/fixed-assets/requests/modifications/report/evidence',
            'uploaded_at': '2026-11-30T00:00:00Z',
          },
        },
        'required_actions': {
          'done_actions': ['initial_check'],
          'next_action': 'halt',
          'approval_request_owner_note': '',
        },
        'timelines': [
          {
            'id': 'timeline',
            'event_type': 'reviewed',
            'name': 'Charge employee debt · Verified decision',
            'occurred_at': '2026-11-30T00:00:00Z',
          },
        ],
      },
    });
    expect(details.status.status, pending.status.status);
    expect(details.incident?.decision, refreshed.incidentDecision);
    expect(details.incident?.decisionReason, 'Verified decision');
    expect(
      details.timelines.timelines.single.name,
      contains('Verified decision'),
    );
    await tester.pumpWidget(
      _app(FixedAssetsModificationDetailsDetailsView(details: details)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Charge employee debt'), findsOneWidget);
    expect(find.text('Verified decision'), findsOneWidget);
  });

  testWidgets('legacy warning targets its own asset in a mixed handover', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final report = _group('pending', 'pending', 'pending');
    expect(report.assets[0].legacyWarningRequestId, isNull);
    expect(report.assets[1].legacyWarningRequestId, 'legacy');
    expect(report.assets[2].legacyWarningRequestId, isNull);

    String? warnedItem;
    String? warningNote;
    Widget page(BrandOwnerFixedAssetsHandoverReportDetailsResponse response) =>
        _app(
          BrandOwnerHandoverDetailsDetailsScreenDetailsView(
            details: response,
            isActionLoading: false,
            onWrittenWarning: (itemId, note) {
              warnedItem = itemId;
              warningNote = note;
            },
            onIncidentDecision: () {},
          ),
        );

    await tester.pumpWidget(page(report));
    await tester.pump(const Duration(milliseconds: 500));
    final warning = find.text(S.current.followupWrittenWarning);
    expect(warning, findsOneWidget);
    expect(find.byType(FixedAssetIncidentPanel), findsNWidgets(2));

    await tester.ensureVisible(warning);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(warning);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final editor = find.byType(EditableText);
    expect(editor, findsOneWidget);
    await tester.enterText(editor, 'Handle with care');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(S.current.followupApplyDecision));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(warnedItem, 'legacy');
    expect(warningNote, 'Handle with care');

    await tester.pumpWidget(
      page(_group('mixed', 'approved', 'close_without_charge')),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('All assets decided'), findsOneWidget);
    expect(warning, findsNothing);
    expect(find.text('Close without charge'), findsOneWidget);
  });
}

Widget _app(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600)),
  child: Builder(
    builder: (context) {
      final size = MediaQuery.sizeOf(context);
      AppResponsive.init(
        context,
        designWidth: size.width,
        designHeight: size.height,
      );
      return MaterialApp(
        theme: AppTheme.light,
        navigatorKey: NavigationService.I.navigatorKey,
        localizationsDelegates: const [
          S.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: Scaffold(body: child),
      );
    },
  ),
);

Map<String, Object?> _incident(String? decision) => {
  'kind': 'damage',
  'reason': 'Reported damage',
  'decision': decision,
  'decision_reason': decision == null ? null : 'Verified decision',
  'can_charge': true,
  'original_value_halalas': 12345,
  'book_value_halalas': 7000,
};

BrandOwnerFixedAssetsHandoverReportDetailsResponse _group(
  String summary,
  String legacyStatus,
  String secondStatus,
) {
  Map<String, Object?> asset(String id, String status, Object? incident) => {
    'id': id,
    'name': id,
    'status': status,
    'subtitle': 'Equipment',
    'affected_value': '70',
    'evidence_caption': 'Inspection',
    'employee_responsible': id == 'legacy' ? 'Legacy employee' : null,
    'incident': incident,
  };
  final signature = {'name': '', 'role_label': '', 'signed_at': '', 'note': ''};
  return BrandOwnerFixedAssetsHandoverReportDetailsResponse.fromJson({
    'data': {
      'id': 'charged',
      'status': summary,
      'incident': _incident('charge'),
      'route_details': {
        'request_id': 'handover',
        'session_code': 'EXAMPLE',
        'from_branch_name': 'Branch',
        'to_branch_name': 'Branch',
        'success_rate': '0%',
        'discrepancies': '3',
        'handover_date': '',
        'session_duration': '',
      },
      'assets': [
        asset('charged', 'charge', _incident('charge')),
        asset('legacy', legacyStatus, null),
        asset(
          'second',
          secondStatus,
          _incident(secondStatus == 'pending' ? null : secondStatus),
        ),
      ],
      'signature_details': {'sender': signature, 'receiver': signature},
      'financial_analysis': {
        'total_affected_value': '210',
        'impact_ratio': '100%',
        'employee_record': '',
      },
    },
  });
}
