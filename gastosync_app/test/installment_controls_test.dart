import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/core/database/app_database.dart';
import 'package:gastosync_app/features/auth/domain/auth_provider.dart';
import 'package:gastosync_app/features/settings/domain/models/user_profile.dart';
import 'package:gastosync_app/features/transactions/data/services/cloud_sync_service.dart';
import 'package:gastosync_app/features/transactions/presentation/widgets/manual_transaction_form_modal.dart';

CloudSyncService _createMockSyncService(AppDatabase db) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 200,
            data: {
              'synced_transactions': 0,
              'synced_bills': 0,
              'synced_credit_cards': 0,
              'synced_budgets': 0,
              'credit_cards': <Map<String, dynamic>>[],
              'transactions': <Map<String, dynamic>>[],
              'bills': <Map<String, dynamic>>[],
              'budgets': <Map<String, dynamic>>[],
            },
          ),
        );
      },
    ),
  );
  return CloudSyncService(database: db, dio: dio);
}

Future<void> _mountModal(
  WidgetTester tester, {
  required AppDatabase db,
  required CloudSyncService mockSync,
  required bool startInBillMode,
}) async {
  const email = 'parcelas.teste@gastosync.local';
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        cloudSyncServiceProvider.overrideWithValue(mockSync),
      ],
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ref.read(authProvider).currentEmail != email) {
                ref.read(authProvider.notifier).state = const AuthState(
                  isAuthenticated: true,
                  currentEmail: email,
                );
                ref.read(userProfileProvider.notifier).updateProfile(
                      fullName: 'David',
                      email: email,
                      syncToCloud: false,
                    );
              }
            });
            return Scaffold(
              body: ManualTransactionFormModal(
                startInBillMode: startInBillMode,
              ),
            );
          },
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

String _readInstallmentInputText(WidgetTester tester) {
  final editableText = tester.widget<EditableText>(
    find.descendant(
      of: find.byKey(const Key('installment_count_input')),
      matching: find.byType(EditableText),
    ),
  );
  return editableText.controller.text;
}

void main() {
  group('ManualTransactionFormModal — Controles de Parcelas', () {
    testWidgets(
      'Boleto Parcelado sincroniza o campo de texto ao pressionar +, - e digitar manualmente',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());
        final mockSync = _createMockSyncService(db);

        await _mountModal(
          tester,
          db: db,
          mockSync: mockSync,
          startInBillMode: true,
        );

        await tester.enterText(
          find.byKey(const Key('manual_amount_field')),
          '1000000',
        );
        await tester.pump();

        final parceladoChip =
            find.byKey(const Key('bill_freq_installment_chip'));
        await tester.ensureVisible(parceladoChip);
        await tester.tap(parceladoChip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(_readInstallmentInputText(tester), equals('2'));

        final incBtn = find.byKey(const Key('installment_increment_button'));
        final decBtn = find.byKey(const Key('installment_decrement_button'));
        await tester.ensureVisible(incBtn);

        for (var i = 0; i < 4; i++) {
          await tester.tap(incBtn);
          await tester.pump();
        }

        expect(_readInstallmentInputText(tester), equals('6'));
        expect(find.textContaining('6x de R\$ 10.000,00'), findsOneWidget);

        for (var i = 0; i < 2; i++) {
          await tester.tap(decBtn);
          await tester.pump();
        }

        expect(_readInstallmentInputText(tester), equals('4'));
        expect(find.textContaining('4x de R\$ 10.000,00'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('installment_count_input')),
          '12',
        );
        await tester.pump();

        expect(_readInstallmentInputText(tester), equals('12'));
        expect(find.textContaining('12x de R\$ 10.000,00'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'Parcelamento no Cartão sincroniza o campo de texto ao incrementar de 1x para 3x',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());
        final mockSync = _createMockSyncService(db);

        await _mountModal(
          tester,
          db: db,
          mockSync: mockSync,
          startInBillMode: false,
        );

        await tester.enterText(
          find.byKey(const Key('manual_amount_field')),
          '30000',
        );
        await tester.pump();

        final creditChip = find.byKey(const Key('payment_method_chip_Crédito'));
        await tester.ensureVisible(creditChip);
        await tester.tap(creditChip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(_readInstallmentInputText(tester), equals('1'));

        final incBtn = find.byKey(const Key('installment_increment_button'));
        await tester.ensureVisible(incBtn);
        await tester.tap(incBtn);
        await tester.pump();
        await tester.tap(incBtn);
        await tester.pump();

        expect(_readInstallmentInputText(tester), equals('3'));
        expect(find.textContaining('3x de R\$ 300,00'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
