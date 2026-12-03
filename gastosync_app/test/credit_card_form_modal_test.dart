import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/core/database/app_database.dart';
import 'package:gastosync_app/features/auth/domain/auth_provider.dart';
import 'package:gastosync_app/features/settings/domain/models/user_profile.dart';
import 'package:gastosync_app/features/transactions/data/services/cloud_sync_service.dart';
import 'package:gastosync_app/features/transactions/presentation/controllers/transactions_controller.dart';
import 'package:gastosync_app/features/transactions/presentation/screens/transactions_screen.dart';
import 'package:gastosync_app/features/transactions/presentation/widgets/credit_card_form_modal.dart';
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

void main() {
  group('CreditCardFormModal unificado & aba Cartões vazia', () {
    testWidgets(
      'Aba Transações > Cartões exibe botão de cadastro mesmo sem cartões e abre CreditCardFormModal',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());
        final mockSync = _createMockSyncService(db);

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
                    if (ref.read(selectedTransactionsSubTabProvider) != 2) {
                      ref
                          .read(selectedTransactionsSubTabProvider.notifier)
                          .selectSubTab(2);
                    }
                  });
                  return const TransactionsScreen();
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Cartões de Crédito'), findsOneWidget);
        expect(find.text('Novo Cartão'), findsOneWidget);
        expect(
          find.byKey(const Key('transactions_cards_empty_state')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('transactions_new_credit_card_button')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('transactions_new_credit_card_button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(
          find.byKey(const Key('credit_card_form_preview_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_name_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_limit_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_closing_day_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_due_day_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_primary_switch')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('credit_card_form_name_field')),
          'Inter Black',
        );
        await tester.enterText(
          find.byKey(const Key('credit_card_form_limit_field')),
          '500000',
        );
        await tester.enterText(
          find.byKey(const Key('credit_card_form_closing_day_field')),
          '21',
        );
        await tester.enterText(
          find.byKey(const Key('credit_card_form_due_day_field')),
          '28',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Fecha dia 21 • Vence dia 28'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('credit_card_form_save_button')),
        );
        await tester.tap(find.byKey(const Key('credit_card_form_save_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final savedCards = await tester.runAsync(
          () => db.select(db.localCreditCards).get(),
        );
        expect(savedCards, isNotNull);
        expect(savedCards!.length, 1);
        expect(savedCards.first.name, 'Inter Black');
        expect(savedCards.first.limitAmount, 5000.0);
        expect(savedCards.first.closingDay, 21);
        expect(savedCards.first.dueDay, 28);
        expect(savedCards.first.isPrimary, isTrue);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'ManualTransactionFormModal usa CreditCardFormModal unificado e seleciona cartão recém-criado',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());
        final mockSync = _createMockSyncService(db);
        const email = 'david.cartao@example.com';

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
                  return const Scaffold(
                    body: ManualTransactionFormModal(),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final creditChip = find.byKey(const Key('payment_method_chip_Crédito'));
        await tester.ensureVisible(creditChip);
        await tester.tap(creditChip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final newCardChip = find.text('+ Novo Cartão');
        await tester.ensureVisible(newCardChip);
        await tester.tap(newCardChip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(CreditCardFormModal), findsOneWidget);
        expect(
          find.byKey(const Key('credit_card_form_closing_day_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_due_day_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('credit_card_form_primary_switch')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('credit_card_form_name_field')),
          'Nubank Roxinho',
        );
        await tester.enterText(
          find.byKey(const Key('credit_card_form_limit_field')),
          '250000',
        );
        await tester.ensureVisible(
          find.byKey(const Key('credit_card_form_save_button')),
        );
        await tester.tap(find.byKey(const Key('credit_card_form_save_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(const Key('credit_card_chip_Nubank Roxinho')),
          findsOneWidget,
        );

        final allSaved = await tester.runAsync(
          () => db.select(db.localCreditCards).get(),
        );
        final savedCards = (allSaved ?? const <LocalCreditCard>[])
            .where((c) => c.userEmail == email)
            .toList();
        expect(savedCards.length, 1);
        expect(savedCards.first.name, 'Nubank Roxinho');
        expect(savedCards.first.limitAmount, 2500.0);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
