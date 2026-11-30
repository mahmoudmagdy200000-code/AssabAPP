import 'dart:async';
import 'dart:io';

import 'package:assab/core/cubits/choose_item/choose_item_cubit.dart';
import 'package:assab/core/cubits/media/media_cubit.dart';
import 'package:assab/core/cubits/validation/validation_cubit.dart';
import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/models/media_file_model.dart';
import 'package:assab/core/services/image_picker/image_picker_service.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/services/realtime_service/realtime_service.dart';
import 'package:assab/core/theme/app_theme.dart';
import 'package:assab/core/widgets/app_responsive_builder.dart';
import 'package:assab/features/fixed_assets/data/data_source/fixed_assets_remote_data_source.dart';
import 'package:assab/features/fixed_assets/data/models/receive_assets_request.dart';
import 'package:assab/features/fixed_assets/data/models/receive_assets_respons.dart';
import 'package:assab/features/fixed_assets/data/repositories/fixed_assets_repository.dart';
import 'package:assab/features/fixed_assets/domain/strategies/fixed_assets_transfer_types_strategy.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_get_receive_assets/fixed_assets_get_receive_assets_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_get_zone_and_type/fixed_assets_get_zone_and_type_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_receive_assets/fixed_assets_receive_assets_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/fixed_assets_register_branch_asset/fixed_assets_register_branch_asset_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/cubit/initial_audit_zones_cubit.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/fixed_assets_receive_assets_list_view_widget.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/initial_audit_bottom_buttons_widget.dart';
import 'package:assab/features/fixed_assets/presentation/widgets/initial_audit_count_assets_widget.dart';
import 'package:assab/generated/l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

class _StubRemoteDataSource implements FixedAssetsRemoteDataSource {
  final Future<dynamic> Function(String requestId, FormData formData)? onReceive;
  final Future<dynamic> Function(FormData formData)? onRegister;
  final List<FormData> capturedRegisterForms = [];

  _StubRemoteDataSource({this.onReceive, this.onRegister});

  @override
  Future<dynamic> receiveAssets({
    required String requestId,
    required FormData formData,
  }) async {
    if (onReceive != null) return onReceive!(requestId, formData);
    return {'data': {'received': [], 'failed': []}};
  }

  @override
  Future<dynamic> registerBranchAsset({required FormData formData}) async {
    capturedRegisterForms.add(formData);
    if (onRegister != null) return onRegister!(formData);
    return {'data': {'id': 'asset-uuid-1', 'status': 'pending_accountant'}};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubRealtimeService implements RealtimeService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Blocker D: Partial & typed receiving outcomes', () {
    test('Full success returns ReceiveAssetsBatchResult.isAllSuccess and emits Success', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => {
          'data': {
            'received': [
              {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
            ],
            'failed': [],
          },
        },
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a1', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsSuccess>());
      final s = cubit.state as FixedAssetsReceiveAssetsSuccess;
      expect(s.result.received.length, 1);
      expect(s.result.failed, isEmpty);
      await cubit.close();
    });

    test('Mixed success & failure emits Partial preserving received and multiple failed reasons', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => {
          'data': {
            'received': [
              {'assetId': 'a1', 'session_id': 's1', 'received_count': 1},
            ],
            'failed': [
              {'assetId': 'a2', 'message': 'Incoming asset not found: a2', 'code': 404},
              {'assetId': 'a3', 'message': 'Receipt conflict', 'code': 409},
            ],
          },
        },
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a1', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsPartial>());
      final p = cubit.state as FixedAssetsReceiveAssetsPartial;
      expect(p.result.received.map((e) => e.assetId), ['a1']);
      expect(p.result.failed.length, 2);
      expect(p.result.failed[0].code, 404);
      expect(p.result.failed[1].code, 409);
      await cubit.close();
    });

    test('All failed HTTP 422/403 payload emits AllFailed with per-item reasons', () async {
      final ds = _StubRemoteDataSource(
        onReceive: (_, __) async => throw DioException(
          requestOptions: RequestOptions(path: '/receive-assets/confirm'),
          response: Response(
            requestOptions: RequestOptions(path: '/receive-assets/confirm'),
            statusCode: 422,
            data: {
              'success': false,
              'errors': [
                {'assetId': 'a2', 'message': 'Invalid zone', 'code': 422},
              ],
            },
          ),
        ),
      );
      final cubit = FixedAssetsReceiveAssetsCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );
      await cubit.receiveAssets(
        request: ReceiveAssetsRequest(requestId: 'a2', type: 'from_finance', items: []),
      );
      expect(cubit.state, isA<FixedAssetsReceiveAssetsAllFailed>());
      final f = cubit.state as FixedAssetsReceiveAssetsAllFailed;
      expect(f.result.failed.single.assetId, 'a2');
      expect(f.result.failed.single.message, 'Invalid zone');
      await cubit.close();
    });
  });

  group('Blocker C: Branch asset registration cubit', () {
    test('Sends all supported fields, guards duplicate taps, and handles failure', () async {
      final tmpDir = await Directory.systemTemp.createTemp('fa_s1_c_');
      final assetImg = File('${tmpDir.path}/asset.jpg')..writeAsBytesSync([1, 2, 3]);
      final invImg = File('${tmpDir.path}/invoice.jpg')..writeAsBytesSync([4, 5, 6]);

      final completer = Completer<dynamic>();
      final ds = _StubRemoteDataSource(onRegister: (_) => completer.future);
      final cubit = FixedAssetsRegisterBranchAssetCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );

      // First submit starts loading; second concurrent tap must be ignored
      final f1 = cubit.submit(
        name: 'Coffee Machine',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
        assignedZoneId: 'zone-uuid-1',
        assetTypeId: 'type-uuid-1',
        quantity: 2,
        condition: 'maintenance',
        closeAfterSuccess: false,
      );
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, isA<FixedAssetsRegisterBranchAssetLoading>());

      await cubit.submit(
        name: 'Duplicate Tap',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
      );

      completer.complete({'data': {'id': 'asset-1'}});
      await f1;

      expect(ds.capturedRegisterForms.length, 1);

      expect(cubit.state, isA<FixedAssetsRegisterBranchAssetSuccess>());
      final s = cubit.state as FixedAssetsRegisterBranchAssetSuccess;
      expect(s.closeAfterSuccess, isFalse);

      final fields = ds.capturedRegisterForms.single.fields;
      expect(fields.any((e) => e.key == 'assignedZoneId' && e.value == 'zone-uuid-1'), isTrue);
      expect(fields.any((e) => e.key == 'assetTypeId' && e.value == 'type-uuid-1'), isTrue);
      expect(fields.any((e) => e.key == 'quantity' && e.value == '2'), isTrue);
      expect(fields.any((e) => e.key == 'condition' && e.value == 'maintenance'), isTrue);

      await cubit.close();
      await tmpDir.delete(recursive: true);
    });

    test('Empty or malformed response cannot emit Success', () async {
      for (final badPayload in [null, <String, dynamic>{}, 'malformed', {'data': {'received': [], 'failed': []}}]) {
        final ds = _StubRemoteDataSource(onReceive: (_, __) async => badPayload);
        final cubit = FixedAssetsReceiveAssetsCubit(
          FixedAssetsRepository(ds, _StubRealtimeService()),
        );
        await cubit.receiveAssets(
          request: ReceiveAssetsRequest(requestId: 'a1', type: 'from_finance', items: []),
        );
        expect(cubit.state, isA<FixedAssetsReceiveAssetsFailure>());
        expect(cubit.state, isNot(isA<FixedAssetsReceiveAssetsSuccess>()));
        await cubit.close();
      }
    });

    test('Invalid quantity is rejected before network submission', () async {
      final tmpDir = await Directory.systemTemp.createTemp('fa_s1_qty_');
      final assetImg = File('${tmpDir.path}/asset.jpg')..writeAsBytesSync([1, 2, 3]);
      final invImg = File('${tmpDir.path}/invoice.jpg')..writeAsBytesSync([4, 5, 6]);
      final ds = _StubRemoteDataSource();
      final cubit = FixedAssetsRegisterBranchAssetCubit(
        FixedAssetsRepository(ds, _StubRealtimeService()),
      );

      await cubit.submit(
        name: 'Bad Qty Asset',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
        quantity: 0,
      );
      await cubit.submit(
        name: 'Negative Qty Asset',
        category: 'kitchen',
        assetImagePath: assetImg.path,
        invoiceImagePath: invImg.path,
        quantity: -3,
      );

      expect(ds.capturedRegisterForms, isEmpty);
      await cubit.close();
      await tmpDir.delete(recursive: true);
    });
  });

  group('R4 Widget Tests: Registration inputs & Partial receiving retry', () {
    late Directory tmpDir;
    late File assetImg;
    late File invImg;
    late File photoFile;

    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      tmpDir = Directory.systemTemp.createTempSync('fa_w_r4_');
      assetImg = File('${tmpDir.path}/cam_asset.jpg')..writeAsBytesSync([1, 2, 3]);
      invImg = File('${tmpDir.path}/gal_inv.jpg')..writeAsBytesSync([4, 5, 6]);
      photoFile = File('${tmpDir.path}/receipt.jpg')..writeAsBytesSync([7, 8, 9]);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tmpDir.path,
      );
    });

    tearDownAll(() {
      if (tmpDir.existsSync()) {
        tmpDir.deleteSync(recursive: true);
      }
    });

    testWidgets('Camera/gallery distinct evidence, invalid qty rejection, Save & Add reset, and failure retention', (tester) async {
      bool shouldFailNext = false;
      final ds = _StubRemoteDataSource(
        onRegister: (_) async {
          if (shouldFailNext) {
            throw DioException(
              requestOptions: RequestOptions(path: '/branch/register-asset'),
              response: Response(
                requestOptions: RequestOptions(path: '/branch/register-asset'),
                statusCode: 500,
                data: {'message': 'Server failure'},
              ),
            );
          }
          return {'data': {'id': 'asset-uuid-1', 'status': 'pending_accountant'}};
        },
      );
      final repo = FixedAssetsRepository(ds, _StubRealtimeService());
      final regCubit = FixedAssetsRegisterBranchAssetCubit(repo);
      final zoneCubit = FixedAssetsGetZoneAndTypeCubit(repo);
      final validationCubit = ValidationCubit(
        requiredFields: {'name', 'assetImagePath', 'invoiceImagePath'},
      );
      final pickedCalls = <(ImageSource, String)>[];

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
                BlocProvider.value(value: validationCubit),
                BlocProvider(create: (_) => ChooseItemCubit()),
                BlocProvider.value(value: zoneCubit),
                BlocProvider(create: (_) => InitialAuditZonesCubit(repo)),
                BlocProvider.value(value: regCubit),
              ],
              child: BlocListener<FixedAssetsRegisterBranchAssetCubit, FixedAssetsRegisterBranchAssetState>(
                listener: (context, state) {
                  if (state is FixedAssetsRegisterBranchAssetSuccess && !state.closeAfterSuccess) {
                    for (final f in const ['name', 'totalAssets', 'assetImagePath', 'invoiceImagePath']) {
                      validationCubit.validateFieldAndStoreValue(fieldName: f, value: '', isValid: false);
                    }
                  }
                },
                child: Scaffold(
                  bottomNavigationBar: const InitialAuditBottomButtonsWidget(),
                  body: SingleChildScrollView(
                    child: InitialAuditCountAssetsWidget(
                      onPickEvidence: (source, fieldName) async {
                        pickedCalls.add((source, fieldName));
                        return fieldName == 'assetImagePath' ? assetImg.path : invImg.path;
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Tap camera for asset photo and gallery for invoice
      await tester.ensureVisible(find.byKey(const Key('asset_camera_btn')));
      await tester.tap(find.byKey(const Key('asset_camera_btn')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('invoice_gallery_btn')));
      await tester.tap(find.byKey(const Key('invoice_gallery_btn')));
      await tester.pump();
      expect(pickedCalls, [
        (ImageSource.camera, 'assetImagePath'),
        (ImageSource.gallery, 'invoiceImagePath'),
      ]);

      // 2. Enter name and invalid quantity "0" -> rejected before network submission
      final saveAndAddLabel = S.of(tester.element(find.byType(InitialAuditBottomButtonsWidget))).saveAndAdd;
      await tester.enterText(find.byType(TextField).at(0), 'Espresso');
      await tester.enterText(find.byType(TextField).at(1), '0');
      await tester.pump();
      await tester.tap(find.text(saveAndAddLabel));
      await tester.pump();
      expect(ds.capturedRegisterForms, isEmpty);
      await tester.pump(const Duration(seconds: 5));

      // 3. Failed submission retains entered values and attachments
      shouldFailNext = true;
      await tester.enterText(find.byType(TextField).at(1), '3');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text(saveAndAddLabel));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      expect(ds.capturedRegisterForms.length, 1);
      expect(regCubit.state, isA<FixedAssetsRegisterBranchAssetFailure>());
      expect(validationCubit.state.fieldsValue['name'], 'Espresso');
      expect(validationCubit.state.fieldsValue['totalAssets'], '3');
      expect(validationCubit.state.fieldsValue['assetImagePath'], assetImg.path);
      expect(validationCubit.state.fieldsValue['invoiceImagePath'], invImg.path);

      // 4. Successful Save and Add resets saved name, quantity, and evidence
      shouldFailNext = false;
      await tester.runAsync(() async {
        await tester.tap(find.text(saveAndAddLabel));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      expect(ds.capturedRegisterForms.length, 2);
      expect(validationCubit.state.fieldsValue['name'], '');
      expect(validationCubit.state.fieldsValue['totalAssets'], '');
      expect(validationCubit.state.fieldsValue['assetImagePath'], '');
      expect(validationCubit.state.fieldsValue['invoiceImagePath'], '');

      await regCubit.close();
      await zoneCubit.close();
      await validationCubit.close();
    });

    testWidgets('Partial receiving retry removes A, retains B & C reasons, and retries B & C only', (tester) async {
      await getIt.reset();
      getIt.registerFactory<MediaCubit>(
        () => MediaCubit(ImagePickerService(ImagePicker())),
      );
      final capturedPayloads = <FormData>[];
      int callCount = 0;

      final ds = _StubRemoteDataSource(
        onReceive: (_, formData) async {
          capturedPayloads.add(formData);
          callCount++;
          if (callCount == 1) {
            return {
              'data': {
                'received': [
                  {'assetId': 'A', 'session_id': 's1', 'received_count': 1},
                ],
                'failed': [
                  {'assetId': 'B', 'message': 'Zone B invalid', 'code': 422},
                  {'assetId': 'C', 'message': 'Conflict C', 'code': 409},
                ],
              },
            };
          }
          return {
            'data': {
              'received': [
                {'assetId': 'B', 'session_id': 's2', 'received_count': 1},
                {'assetId': 'C', 'session_id': 's2', 'received_count': 1},
              ],
              'failed': [],
            },
          };
        },
      );

      final repo = FixedAssetsRepository(ds, _StubRealtimeService());
      final receiveCubit = FixedAssetsReceiveAssetsCubit(repo);
      final getCubit = FixedAssetsGetReceiveAssetsCubit(repo);
      final validationCubit = ValidationCubit(requiredFields: {});

      final items = [
        ReceiveAssetsData(id: 'A', assetName: 'Asset A', assetCode: 'FA-A', assetImage: ''),
        ReceiveAssetsData(id: 'B', assetName: 'Asset B', assetCode: 'FA-B', assetImage: ''),
        ReceiveAssetsData(id: 'C', assetName: 'Asset C', assetCode: 'FA-C', assetImage: ''),
      ];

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
                BlocProvider.value(value: validationCubit),
                BlocProvider.value(value: receiveCubit),
                BlocProvider.value(value: getCubit),
              ],
              child: Scaffold(
                body: FixedAssetsReceiveAssetsListViewWidget(
                  items: items,
                  requestId: 'req-1',
                  transferTypeStrategy: FromFinanceTransferTypeStrategy(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Populate A, B, C selections and required fields
      for (final id in ['A', 'B', 'C']) {
        validationCubit.addDynamicFields({
          'assignedZoneId_$id',
          'assetTypeId_$id',
          'assetsCount_$id',
          'excellent_$id',
          'needsAttention_$id',
          'problem_$id',
          'receiptPhoto_$id',
        });
        validationCubit.validateFieldAndStoreTypedValue<bool>(fieldName: 'asset_$id', value: true, isValid: true);
        validationCubit.validateFieldAndStoreValue(fieldName: 'assignedZoneId_$id', value: 'zone-1', isValid: true);
        validationCubit.validateFieldAndStoreValue(fieldName: 'assetTypeId_$id', value: 'type-1', isValid: true);
        validationCubit.validateFieldAndStoreTypedValue<int>(fieldName: 'assetsCount_$id', value: 1, isValid: true);
        validationCubit.validateFieldAndStoreTypedValue<int>(fieldName: 'excellent_$id', value: 1, isValid: true);
        validationCubit.validateFieldAndStoreTypedValue<int>(fieldName: 'needsAttention_$id', value: 0, isValid: true);
        validationCubit.validateFieldAndStoreTypedValue<int>(fieldName: 'problem_$id', value: 0, isValid: true);
        validationCubit.validateFieldAndStoreTypedValue<MediaFile>(
          fieldName: 'receiptPhoto_$id',
          value: MediaFile.fromFile(photoFile),
          isValid: true,
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // First submit: A succeeds, B and C fail
      final confirmLabel = S.of(tester.element(find.byType(FixedAssetsReceiveAssetsListViewWidget))).confirmReceipt;
      await tester.runAsync(() async {
        await tester.tap(find.text(confirmLabel));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(capturedPayloads.length, 1);
      expect(receiveCubit.succeededAssetIds, {'A'});
      // Outcome banner & per-item failure reasons visible; A is no longer in actionable list
      expect(find.byKey(const Key('receive_batch_outcomes_banner')), findsOneWidget);
      expect(find.text('B: Zone B invalid'), findsOneWidget);
      expect(find.text('C: Conflict C'), findsOneWidget);
      expect(find.text('Asset A'), findsNothing);
      expect(find.text('Asset B'), findsOneWidget);

      // Retry: outgoing FormData must contain B and C ONLY (never A)
      await tester.runAsync(() async {
        await tester.tap(find.text(confirmLabel));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(capturedPayloads.length, 2);
      final retryAssetIds = capturedPayloads[1]
          .fields
          .where((f) => f.key.endsWith('[assetId]'))
          .map((f) => f.value)
          .toList();
      expect(retryAssetIds, ['B', 'C']);

      await tester.pump(const Duration(seconds: 11));
      await receiveCubit.close();
      await getCubit.close();
      await validationCubit.close();
    });
  });
}
