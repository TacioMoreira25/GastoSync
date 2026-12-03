import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/core/database/app_database.dart';
import 'package:gastosync_app/core/network/dio_client.dart';
import 'package:gastosync_app/core/widgets/gastosync_top_header.dart';
import 'package:gastosync_app/features/auth/domain/auth_provider.dart';
import 'package:gastosync_app/features/dashboard/domain/services/financial_health_engine.dart';
import 'package:gastosync_app/features/planning/domain/models/credit_card_model.dart';
import 'package:gastosync_app/features/settings/domain/models/user_profile.dart';
import 'package:gastosync_app/features/transactions/domain/models/bill.dart';
import 'package:gastosync_app/features/transactions/domain/models/transaction.dart';

void main() {
  group('FiboChatNotifier contexto, boletos, modo da conta e reset', () {
    test(
      'buildFinancialContext inclui modo da conta, boletos detalhados, cartões, metas e respeita <= 1950 caracteres',
      () {
        final referenceDate = DateTime(2026, 12, 3);
        const profile = UserProfile(
          fullName: 'David Gomes',
          email: 'david@gastosync.com',
          accountLabel: 'Conta pessoal',
          monthlyBaseIncome: 4500.0,
          savingsRateTarget: 20.0,
          reminderTime1: '08:30',
          reminderTime2: '19:00',
          emailBillNotifications: true,
        );

        final txs = [
          Transaction(
            id: 1,
            description: 'Supermercado',
            amount: 240.50,
            date: DateTime(2026, 12, 2),
            type: TransactionType.expense,
            category: 'Alimentação',
            paymentMethod: 'Débito',
          ),
          Transaction(
            id: 2,
            description: 'Salário',
            amount: 4500.0,
            date: DateTime(2026, 12, 1),
            type: TransactionType.income,
            category: 'Renda',
            paymentMethod: 'PIX',
          ),
        ];

        final metrics = FinancialHealthEngine.calculate(
          txs,
          monthlyBaseIncome: profile.monthlyBaseIncome,
          referenceDate: referenceDate,
        );

        final bills = [
          Bill(
            id: 1,
            description: 'Internet Fibra',
            amount: 119.90,
            dueDate: DateTime(2026, 12, 5),
            category: 'Moradia',
            isRecurring: true,
          ),
          Bill(
            id: 2,
            description: 'Conta de Luz',
            amount: 185.00,
            dueDate: DateTime(2026, 12, 3),
            category: 'Moradia',
          ),
          Bill(
            id: 3,
            description: 'Streaming Plus',
            amount: 49.90,
            dueDate: DateTime(2026, 12, 10),
            category: 'Lazer',
            isCreditCardCharge: true,
          ),
        ];

        final contextText = FiboChatNotifier.buildFinancialContext(
          profile: profile,
          metrics: metrics,
          transactions: txs,
          bills: bills,
          budgets: [
            LocalBudget(
              id: 1,
              userEmail: 'david@gastosync.com',
              category: 'Moradia',
              limitAmount: 1000.0,
              month: 12,
              year: 2026,
            ),
          ],
          cardSummaries: [
            CreditCardUsageSummary(
              card: const CreditCard(
                id: 1,
                name: 'Nubank',
                limitAmount: 3000.0,
                dueDay: 12,
              ),
              fixedSubscriptionsAmount: 49.90,
              variablePurchasesAmount: 600.0,
            ),
          ],
          isCloudSession: true,
          isEmailVerified: true,
          pendingSyncCount: 2,
          referenceDate: referenceDate,
        );

        expect(contextText.length, lessThanOrEqualTo(1950));
        expect(contextText, contains('Online (sincronizado na nuvem)'));
        expect(contextText, contains('E-mail: verificado'));
        expect(contextText, contains('Pendências sync: 2'));
        expect(contextText, contains('08:30 e 19:00'));
        expect(contextText, contains('Conta de Luz: R\$ 185,00 (03/12/2026 · Vence hoje)'));
        expect(contextText, contains('Internet Fibra: R\$ 119,90 (05/12/2026 · Vence em 2d)'));
        expect(contextText, contains('Streaming Plus: R\$ 49,90'));
        expect(contextText, contains('Nubank'));
        expect(contextText, contains('Moradia'));
        expect(contextText, contains('Supermercado'));

        // Teste com grande quantidade de boletos e lançamentos ainda respeitando <= 1950 chars
        final manyBills = List.generate(
          15,
          (i) => Bill(
            id: i + 1,
            description: 'Boleto Detalhado Serviço Mensal Número ${i + 1}',
            amount: 100.0 + i,
            dueDate: referenceDate.add(Duration(days: i)),
            category: 'Moradia',
          ),
        );
        final manyTxs = List.generate(
          10,
          (i) => Transaction(
            id: i + 1,
            description: 'Compra Supermercado Extensa Item ${i + 1}',
            amount: 55.0 + i,
            date: referenceDate,
            type: TransactionType.expense,
            category: 'Alimentação',
          ),
        );

        final compacted = FiboChatNotifier.buildFinancialContext(
          profile: profile,
          metrics: metrics,
          transactions: manyTxs,
          bills: manyBills,
          budgets: [
            for (var i = 0; i < 8; i++)
              LocalBudget(
                id: i + 1,
                userEmail: 'david@gastosync.com',
                category: 'CategoriaLonga$i',
                limitAmount: 500.0,
                month: 12,
                year: 2026,
              ),
          ],
          isCloudSession: false,
          referenceDate: referenceDate,
        );

        expect(compacted.length, lessThanOrEqualTo(1950));
        expect(compacted, contains('Offline / Local'));
        expect(compacted, contains('DIRETRIZ:'));
      },
    );

    test(
      'buildLocalFallbackReply lista boletos a vencer e informa modo da conta mesmo sem transações',
      () {
        final referenceDate = DateTime(2026, 12, 3);
        const profile = UserProfile(
          fullName: 'David Gomes',
          email: 'david@gastosync.com',
          accountLabel: 'Conta pessoal',
          monthlyBaseIncome: 3000.0,
          savingsRateTarget: 20.0,
          reminderTime1: '09:00',
          reminderTime2: '18:00',
        );

        final emptyMetrics = FinancialHealthEngine.calculate(
          const <Transaction>[],
          referenceDate: referenceDate,
        );

        final bills = [
          Bill(
            id: 1,
            description: 'Aluguel',
            amount: 1200.0,
            dueDate: DateTime(2026, 12, 6),
            category: 'Moradia',
          ),
          Bill(
            id: 2,
            description: 'Energia',
            amount: 160.0,
            dueDate: DateTime(2026, 12, 3),
            category: 'Moradia',
          ),
        ];

        final billsReply = FiboChatNotifier.buildLocalFallbackReply(
          'Quais boletos vão vencer?',
          emptyMetrics,
          profile,
          bills: bills,
          referenceDate: referenceDate,
        );

        expect(billsReply, contains('Boletos em aberto (2)'));
        expect(billsReply, contains('Energia'));
        expect(billsReply, contains('03/12/2026'));
        expect(billsReply, contains('Vence hoje'));
        expect(billsReply, contains('Aluguel'));
        expect(billsReply, contains('06/12/2026'));

        final modeReply = FiboChatNotifier.buildLocalFallbackReply(
          'Qual o modo da minha conta após a mudança?',
          emptyMetrics,
          profile,
          isCloudSession: true,
          isEmailVerified: true,
          pendingSyncCount: 1,
          referenceDate: referenceDate,
        );

        expect(modeReply, contains('Online (sincronizado na nuvem)'));
        expect(modeReply, contains('E-mail verificado'));
        expect(modeReply, contains('09:00'));
        expect(modeReply, contains('18:00'));
        expect(modeReply, contains('1** item(ns) pendente(s)'));
      },
    );

    test(
      'fiboChatControllerProvider envia contexto completo para a IA e reinicia histórico ao trocar de conta',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());

        String? capturedContext;
        final mockDio = Dio();
        mockDio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path.contains('/api/v1/agent/chat')) {
                final body = Map<String, dynamic>.from(options.data as Map);
                capturedContext = body['financial_context'] as String?;
                handler.resolve(
                  Response<Map<String, dynamic>>(
                    requestOptions: options,
                    statusCode: 200,
                    data: {'reply': 'Resposta mockada da IA'},
                  ),
                );
                return;
              }
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'status': 'ok'},
                ),
              );
            },
          ),
        );

        const userA = 'conta.a@example.com';
        await db.insertBill(
          LocalBillsCompanion.insert(
            userEmail: const drift.Value(userA),
            description: 'IPTU Parcela',
            amount: 210.0,
            dueDate: DateTime(2026, 12, 8),
            category: 'Moradia',
          ),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            dioProvider.overrideWithValue(mockDio),
          ],
        );
        addTearDown(container.dispose);

        container.read(authProvider.notifier).state = const AuthState(
          isAuthenticated: true,
          currentEmail: userA,
          token: 'jwt-a',
          isEmailVerified: true,
        );
        container.read(userProfileProvider.notifier).updateProfile(
              fullName: 'Conta A',
              email: userA,
              jwtToken: 'jwt-a',
              syncToCloud: false,
            );

        await container
            .read(fiboChatControllerProvider.notifier)
            .sendMessage('Quais boletos vão vencer?');

        expect(capturedContext, isNotNull);
        expect(capturedContext, contains('Online (sincronizado na nuvem)'));
        expect(capturedContext, contains('IPTU Parcela'));
        expect(
          container.read(fiboChatControllerProvider).messages.length,
          3,
        );

        // Trocar de conta reinicia o histórico do chat
        container.read(authProvider.notifier).state = const AuthState(
          isAuthenticated: true,
          currentEmail: 'conta.b@example.com',
          token: null,
          isEmailVerified: false,
        );

        expect(
          container.read(fiboChatControllerProvider).messages.length,
          1,
        );
      },
    );

    test(
      'Modo Simplificado omite saldo/reserva/score no contexto e no fallback ao perguntar saldo ou gasto',
      () async {
        final referenceDate = DateTime(2026, 12, 3);
        const simplifiedProfile = UserProfile(
          fullName: 'David Gomes',
          email: 'david@gastosync.com',
          monthlyBaseIncome: 4000.0,
          savingsRateTarget: 20.0,
          isSimplifiedMode: true,
        );

        final txs = [
          Transaction(
            id: 1,
            description: 'Supermercado',
            amount: 250.0,
            date: DateTime(2026, 12, 2),
            type: TransactionType.expense,
            category: 'Alimentação',
            paymentMethod: 'Débito',
          ),
        ];

        final metrics = FinancialHealthEngine.calculate(
          txs,
          monthlyBaseIncome: simplifiedProfile.monthlyBaseIncome,
          referenceDate: referenceDate,
        );

        final bills = [
          Bill(
            id: 1,
            description: 'Aluguel',
            amount: 900.0,
            dueDate: DateTime(2026, 12, 5),
            category: 'Moradia',
          ),
        ];

        final contextText = FiboChatNotifier.buildFinancialContext(
          profile: simplifiedProfile,
          metrics: metrics,
          transactions: txs,
          bills: bills,
          budgets: [
            LocalBudget(
              id: 1,
              userEmail: 'david@gastosync.com',
              category: 'Moradia',
              limitAmount: 1000.0,
              month: 12,
              year: 2026,
            ),
          ],
          referenceDate: referenceDate,
        );

        expect(contextText.length, lessThanOrEqualTo(1950));
        expect(contextText, contains('Modo Simplificado'));
        expect(contextText, contains('PROIBIDO dizer "não temos controle de saldo"'));
        expect(contextText, contains('NUNCA invente valores não ditos pelo usuário'));
        expect(contextText, contains('Aluguel: R\$ 900,00'));
        expect(contextText, isNot(contains('Renda base:')));
        expect(contextText, isNot(contains('Score ')));
        expect(contextText, isNot(contains('Burn Rate')));
        expect(contextText, isNot(contains('Saldo R\$')));

        final emptyMetrics = FinancialHealthEngine.calculate(
          const <Transaction>[],
          referenceDate: referenceDate,
        );

        final spendReply = FiboChatNotifier.buildLocalFallbackReply(
          'Posso gastar R\$ 100 hoje?',
          emptyMetrics,
          simplifiedProfile,
          bills: bills,
          referenceDate: referenceDate,
        );

        expect(spendReply, contains('Aluguel'));
        expect(spendReply, contains('R\$ 900,00'));
        expect(spendReply, contains('05/12'));
        expect(spendReply.toLowerCase(), isNot(contains('não temos controle de saldo')));
        expect(spendReply.toLowerCase(), isNot(contains('não há controle de saldo')));
        expect(spendReply.toLowerCase(), isNot(contains('sem controle de saldo')));
        expect(spendReply, isNot(contains('saldo atual é R\$ 0,00')));

        final balanceReply = FiboChatNotifier.buildLocalFallbackReply(
          'Qual meu saldo atual?',
          emptyMetrics,
          simplifiedProfile,
          bills: bills,
          referenceDate: referenceDate,
        );

        expect(balanceReply, contains('Modo Simplificado'));
        expect(balanceReply, contains('boletos, faturas e gastos'));
        expect(balanceReply, contains('R\$ 900,00'));
        expect(balanceReply.toLowerCase(), isNot(contains('não temos controle de saldo')));
        expect(balanceReply.toLowerCase(), isNot(contains('sem controle de saldo')));

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() => db.close());

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        await container
            .read(userProfileProvider.notifier)
            .setSimplifiedMode(true);

        final state = container.read(fiboChatControllerProvider);
        expect(state.messages.length, 1);
        expect(state.messages.first.text, contains('contas, boletos e gastos'));
      },
    );
  });
}
