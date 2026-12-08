import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/domain/models/user_profile.dart';
import 'connection/connection.dart' as impl;

part 'app_database.g.dart';

/// Resultado estruturado da baixa transacional de um boleto (`payBillAndCreateTransaction`)
class PayBillResult {
  const PayBillResult({
    required this.paidBillId,
    required this.isCreditCardCharge,
    this.createdTransactionId,
    this.createdTransactionUuid,
    this.nextRecurringBillId,
  });

  final int paidBillId;
  final bool isCreditCardCharge;
  final int? createdTransactionId;
  final String? createdTransactionUuid;
  final int? nextRecurringBillId;
}

/// Tabela de Transações com suporte a sincronização offline-first, UUID, forma de pagamento, vínculo de cartão e soft delete (Schema v3)
class LocalTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientUuid => text().withDefault(const Constant(''))();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  TextColumn get description => text().withLength(min: 1, max: 255)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();
  TextColumn get type => text()(); // 'income' ou 'expense'
  TextColumn get category => text()();
  TextColumn get paymentMethod => text().withDefault(const Constant('PIX'))();
  TextColumn get creditCardUuid => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// Tabela de Boletos e Contas a Pagar com suporte a linha digitável/PIX, recorrência mensal e cobranças embutidas na fatura do cartão (Schema v3)
class LocalBills extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientUuid => text().withDefault(const Constant(''))();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  TextColumn get description => text().withLength(min: 1, max: 255)();
  RealColumn get amount => real()();
  DateTimeColumn get dueDate => dateTime()();
  TextColumn get category => text()();
  TextColumn get barcode => text().withDefault(const Constant(''))();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  BoolColumn get isCreditCardCharge =>
      boolean().withDefault(const Constant(false))();
  TextColumn get creditCardUuid => text().nullable()();
  TextColumn get status =>
      text().withDefault(const Constant('pending'))(); // 'pending', 'paid', 'overdue'
  DateTimeColumn get paidAt => dateTime().nullable()();
  IntColumn get linkedTransactionId => integer().nullable()();
  TextColumn get linkedTxUuid => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// Tabela de Cartões de Crédito com limite e faixa saudável de relacionamento bancário (50% a 80%) (Schema v3)
class LocalCreditCards extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientUuid => text().withDefault(const Constant(''))();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  RealColumn get limitAmount => real()();
  RealColumn get targetMinPercent =>
      real().withDefault(const Constant(50.0))();
  RealColumn get targetMaxPercent =>
      real().withDefault(const Constant(80.0))();
  IntColumn get dueDay => integer().withDefault(const Constant(10))();
  IntColumn get closingDay => integer().withDefault(const Constant(3))();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(false))();
  RealColumn get manualInvoiceAmount => real().nullable()();
  TextColumn get manualInvoiceMonth => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// Tabela de Metas e Limites Orçamentários isolada por conta (`userEmail`)
class LocalBudgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  TextColumn get category => text()();
  RealColumn get limitAmount => real()();
  IntColumn get month => integer()();
  IntColumn get year => integer()();
}

/// Tabela de Snapshots de Métricas Consolidadas (9 Métricas de Saúde Financeira) isolada por conta (`userEmail`)
class LocalMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  DateTimeColumn get calculatedAt => dateTime()();
  RealColumn get currentBalance => real()();
  RealColumn get totalIncome => real()();
  RealColumn get totalExpense => real()();
  RealColumn get savingsRate => real()();
  RealColumn get emergencyMonths => real()();
  RealColumn get incomeCommitment => real()();
  RealColumn get dailyBurnRate => real()();
  RealColumn get monthEndProjection => real()();
  RealColumn get healthScore => real()(); // 0 a 100
}

/// Tabela de Histórico de Insights do Agente de IA (Llama 3.3) isolada por conta (`userEmail`)
class LocalAgentInsights extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get userEmail =>
      text().withDefault(const Constant('marcos.pereira@gastosync.local'))();
  IntColumn get transactionId => integer().nullable()();
  TextColumn get rawSuggestion => text()();
  RealColumn get confidenceScore => real()();
  TextColumn get categorySuggested => text()();
  TextColumn get budgetTip => text()();
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(
  tables: [
    LocalTransactions,
    LocalBills,
    LocalCreditCards,
    LocalBudgets,
    LocalMetrics,
    LocalAgentInsights,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(impl.constructDb());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(localTransactions, localTransactions.userEmail);
          }
          if (from < 3) {
            await m.addColumn(localTransactions, localTransactions.clientUuid);
            await m.addColumn(
              localTransactions,
              localTransactions.paymentMethod,
            );
            await m.addColumn(
              localTransactions,
              localTransactions.creditCardUuid,
            );
            await m.addColumn(localTransactions, localTransactions.updatedAt);
            await m.addColumn(localTransactions, localTransactions.deletedAt);

            await m.addColumn(localBudgets, localBudgets.userEmail);
            await m.addColumn(localMetrics, localMetrics.userEmail);
            await m.addColumn(
              localAgentInsights,
              localAgentInsights.userEmail,
            );

            await m.createTable(localBills);
            await m.createTable(localCreditCards);
          }
          if (from < 4) {
            await customStatement(
              "DELETE FROM local_budgets WHERE (category = 'Alimentação' AND limit_amount = 1200.0) OR (category = 'Moradia' AND limit_amount = 1800.0) OR (category = 'Transporte' AND limit_amount = 600.0) OR (category = 'Lazer' AND limit_amount = 500.0);",
            );
            await customStatement(
              "DELETE FROM local_credit_cards WHERE name = 'Cartão Principal' AND limit_amount = 1500.0;",
            );
          }
          if (from < 5) {
            await m.addColumn(
              localCreditCards,
              localCreditCards.manualInvoiceAmount,
            );
            await m.addColumn(
              localCreditCards,
              localCreditCards.manualInvoiceMonth,
            );
          }
          if (from < 6) {
            await m.addColumn(
              localCreditCards,
              localCreditCards.closingDay,
            );
          }
        },
      );

  /// Por padrão, as contas iniciam sem nenhuma predefinição de categorias/metas
  static const Map<String, double> defaultCategoryBudgets = <String, double>{};

  /// Stream reativa de transações ativas (`deletedAt IS NULL`) filtradas por conta (`userEmail`) ordenadas por data
  Stream<List<LocalTransaction>> watchAllTransactions({String? userEmail}) {
    final query = select(localTransactions)
      ..where((t) => t.deletedAt.isNull());
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((t) => t.userEmail.equals(normalized));
    }
    return (query
          ..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  /// Inserção de nova transação garantindo `clientUuid` e `updatedAt` (T025)
  Future<int> insertTransaction(LocalTransactionsCompanion entry) {
    final now = DateTime.now();
    final hasUuid =
        entry.clientUuid.present && entry.clientUuid.value.trim().isNotEmpty;
    final companion = entry.copyWith(
      clientUuid: hasUuid ? entry.clientUuid : Value(generateClientUuid()),
      updatedAt: entry.updatedAt.present ? entry.updatedAt : Value(now),
    );
    return into(localTransactions).insert(companion);
  }

  /// Atualização de transação existente por ID marcando `isSynced = false` e `updatedAt = now` (T025)
  Future<int> updateTransaction(
    int transactionId,
    LocalTransactionsCompanion entry,
  ) {
    final now = DateTime.now();
    final companion = entry.copyWith(
      isSynced: entry.isSynced.present ? entry.isSynced : const Value(false),
      updatedAt: entry.updatedAt.present ? entry.updatedAt : Value(now),
    );
    return (update(localTransactions)..where((t) => t.id.equals(transactionId)))
        .write(companion);
  }

  /// Exclusão de transação por ID (suporta soft delete por padrão para propagar `deleted_at` na nuvem) (T025)
  Future<int> deleteTransactionById(
    int transactionId, {
    bool softDelete = true,
  }) async {
    if (softDelete) {
      final now = DateTime.now();
      final target = await (select(localTransactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      final validUuid = (target != null &&
              target.clientUuid.trim().isNotEmpty &&
              target.clientUuid.trim() !=
                  '00000000-0000-4000-8000-000000000001')
          ? target.clientUuid.trim()
          : generateClientUuid();

      final updatedRows = await (update(localTransactions)
            ..where((t) => t.id.equals(transactionId)))
          .write(
        LocalTransactionsCompanion(
          clientUuid: Value(validUuid),
          deletedAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );

      if (target != null && target.clientUuid.trim().isNotEmpty) {
        await (update(localTransactions)
              ..where(
                (t) =>
                    t.userEmail.equals(target.userEmail) &
                    t.clientUuid.equals(target.clientUuid.trim()) &
                    t.deletedAt.isNull(),
              ))
            .write(
          LocalTransactionsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            isSynced: const Value(false),
          ),
        );
      }
      return updatedRows;
    }
    return (delete(localTransactions)..where((t) => t.id.equals(transactionId)))
        .go();
  }

  /// Lista todas as transações da conta (`userEmail`), incluindo exclusões lógicas (`deletedAt != null`),
  /// para impedir que `pullFromCloud` restaure transações apagadas localmente.
  Future<List<LocalTransaction>> getAllTransactionsIncludingDeleted({
    String? userEmail,
  }) {
    final query = select(localTransactions);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((t) => t.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Lista todos os boletos da conta (`userEmail`), incluindo exclusões lógicas (`deletedAt != null`),
  /// para impedir que `pullFromCloud` restaure boletos apagados localmente.
  Future<List<LocalBill>> getAllBillsIncludingDeleted({
    String? userEmail,
  }) {
    final query = select(localBills);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((b) => b.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Lista todas as transações pendentes de sincronização (`isSynced = false`), incluindo exclusões lógicas (`deletedAt != null`) (T025/T026)
  Future<List<LocalTransaction>> getPendingSyncTransactions({
    String? userEmail,
  }) {
    final query = select(localTransactions)
      ..where((t) => t.isSynced.equals(false));
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((t) => t.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Lista todos os boletos pendentes de sincronização (`isSynced = false`), incluindo exclusões lógicas (`deletedAt != null`) (T025/T026)
  Future<List<LocalBill>> getPendingSyncBills({
    String? userEmail,
  }) {
    final query = select(localBills)..where((b) => b.isSynced.equals(false));
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((b) => b.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Lista todos os cartões da conta (`userEmail`), incluindo exclusões lógicas (`deletedAt != null`),
  /// para impedir que `pullFromCloud` restaure cartões apagados localmente.
  Future<List<LocalCreditCard>> getAllCreditCardsIncludingDeleted({
    String? userEmail,
  }) {
    final query = select(localCreditCards);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((c) => c.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Lista todos os cartões pendentes de sincronização (`isSynced = false`), incluindo tombstones (`deletedAt != null`).
  Future<List<LocalCreditCard>> getPendingSyncCreditCards({
    String? userEmail,
  }) {
    final query = select(localCreditCards)
      ..where((c) => c.isSynced.equals(false));
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((c) => c.userEmail.equals(normalized));
    }
    return query.get();
  }

  /// Marca um cartão de crédito como sincronizado com o backend.
  Future<bool> markCreditCardAsSynced(int cardId) {
    return (update(localCreditCards)..where((c) => c.id.equals(cardId)))
        .write(const LocalCreditCardsCompanion(isSynced: Value(true)))
        .then((rows) => rows > 0);
  }

  /// Hidrata um cartão vindo da nuvem (`pullFromCloud`), preservando alterações ou exclusões locais pendentes.
  Future<bool> upsertPulledCreditCard({
    required String clientUuid,
    required String userEmail,
    required String name,
    required double limitAmount,
    required double targetMinPercent,
    required double targetMaxPercent,
    required int dueDay,
    int? closingDay,
    required bool isPrimary,
    double? manualInvoiceAmount,
    String? manualInvoiceMonth,
    DateTime? updatedAt,
  }) async {
    final normalizedEmail = userEmail.trim().toLowerCase();
    final normalizedUuid = clientUuid.trim().toLowerCase();
    final trimmedName = name.trim();
    if (normalizedUuid.isEmpty || trimmedName.isEmpty || limitAmount <= 0) {
      return false;
    }

    final normalizedManualMonth =
        (manualInvoiceAmount != null &&
                manualInvoiceAmount >= 0 &&
                manualInvoiceMonth != null &&
                manualInvoiceMonth.trim().length == 7)
            ? manualInvoiceMonth.trim()
            : null;
    final normalizedManualAmount =
        normalizedManualMonth != null ? manualInvoiceAmount : null;

    final existingRows = await (select(localCreditCards)
          ..where((c) => c.userEmail.equals(normalizedEmail)))
        .get();
    LocalCreditCard? match;
    for (final row in existingRows) {
      if (row.clientUuid.trim().toLowerCase() == normalizedUuid) {
        match = row;
        break;
      }
    }

    if (match != null) {
      // Nunca sobrescreve edição/exclusão local ainda não enviada à nuvem
      if (!match.isSynced || match.deletedAt != null) {
        return false;
      }

      final sameManualAmount = (match.manualInvoiceAmount == null &&
              normalizedManualAmount == null) ||
          (match.manualInvoiceAmount != null &&
              normalizedManualAmount != null &&
              (match.manualInvoiceAmount! - normalizedManualAmount).abs() <=
                  0.001);

      final validClosingDay =
          (closingDay != null && closingDay >= 1 && closingDay <= 31)
              ? closingDay
              : null;

      final changed = match.name != trimmedName ||
          (match.limitAmount - limitAmount).abs() > 0.001 ||
          (match.targetMinPercent - targetMinPercent).abs() > 0.01 ||
          (match.targetMaxPercent - targetMaxPercent).abs() > 0.01 ||
          match.dueDay != dueDay ||
          (validClosingDay != null && match.closingDay != validClosingDay) ||
          match.isPrimary != isPrimary ||
          !sameManualAmount ||
          match.manualInvoiceMonth != normalizedManualMonth;
      if (!changed) {
        return false;
      }

      await (update(localCreditCards)..where((c) => c.id.equals(match!.id)))
          .write(
        LocalCreditCardsCompanion(
          name: Value(trimmedName),
          limitAmount: Value(limitAmount),
          targetMinPercent: Value(targetMinPercent),
          targetMaxPercent: Value(targetMaxPercent),
          dueDay: Value(dueDay.clamp(1, 31)),
          closingDay: validClosingDay != null
              ? Value(validClosingDay)
              : const Value.absent(),
          isPrimary: Value(isPrimary),
          manualInvoiceAmount: Value(normalizedManualAmount),
          manualInvoiceMonth: Value(normalizedManualMonth),
          isSynced: const Value(true),
          updatedAt: Value(updatedAt ?? DateTime.now()),
        ),
      );
      return true;
    }

    await into(localCreditCards).insert(
      LocalCreditCardsCompanion.insert(
        clientUuid: Value(normalizedUuid),
        userEmail: Value(normalizedEmail),
        name: trimmedName,
        limitAmount: limitAmount,
        targetMinPercent: Value(targetMinPercent),
        targetMaxPercent: Value(targetMaxPercent),
        dueDay: Value(dueDay.clamp(1, 31)),
        closingDay: Value((closingDay ?? 3).clamp(1, 31)),
        isPrimary: Value(isPrimary),
        manualInvoiceAmount: Value(normalizedManualAmount),
        manualInvoiceMonth: Value(normalizedManualMonth),
        isSynced: const Value(true),
        updatedAt: Value(updatedAt ?? DateTime.now()),
      ),
    );
    return true;
  }

  /// Atualiza (ou limpa, quando `manualInvoiceAmount == null`) o valor informado manualmente
  /// para a fatura atual do cartão no mês `manualInvoiceMonth` (`YYYY-MM`).
  Future<int> updateCreditCardManualInvoice(
    int cardId, {
    double? manualInvoiceAmount,
    String? manualInvoiceMonth,
  }) {
    final now = DateTime.now();
    final hasValidManual = manualInvoiceAmount != null &&
        manualInvoiceAmount >= 0 &&
        manualInvoiceMonth != null &&
        manualInvoiceMonth.trim().length == 7;
    return (update(localCreditCards)..where((c) => c.id.equals(cardId))).write(
      LocalCreditCardsCompanion(
        manualInvoiceAmount: Value(hasValidManual ? manualInvoiceAmount : null),
        manualInvoiceMonth:
            Value(hasValidManual ? manualInvoiceMonth.trim() : null),
        isSynced: const Value(false),
        updatedAt: Value(now),
      ),
    );
  }

  /// Atualização de status de sincronização com o backend
  Future<bool> markAsSynced(int transactionId) {
    return (update(localTransactions)..where((t) => t.id.equals(transactionId)))
        .write(const LocalTransactionsCompanion(isSynced: Value(true)))
        .then((rows) => rows > 0);
  }

  /// Gera um identificador universal UUID v4 compatível com RFC 4122 para `clientUuid`
  static String generateClientUuid() {
    Random random;
    try {
      random = Random.secure();
    } catch (_) {
      random = Random();
    }
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // versão 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante RFC 4122

    String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }

  /// Calcula a data de vencimento do mês seguinte com ajuste para dias 28/29/30/31
  static DateTime _calculateNextMonthDueDate(DateTime currentDueDate) {
    final nextYear = currentDueDate.month == 12
        ? currentDueDate.year + 1
        : currentDueDate.year;
    final nextMonth =
        currentDueDate.month == 12 ? 1 : currentDueDate.month + 1;
    final lastDayOfNextMonth = DateTime(nextYear, nextMonth + 1, 0).day;
    final clampedDay = currentDueDate.day > lastDayOfNextMonth
        ? lastDayOfNextMonth
        : currentDueDate.day;
    return DateTime(
      nextYear,
      nextMonth,
      clampedDay,
      currentDueDate.hour,
      currentDueDate.minute,
      currentDueDate.second,
    );
  }

  /// Stream reativa de todos os boletos ativos (`deletedAt IS NULL`) filtrados por conta (`userEmail`) e ordenados por vencimento (T013)
  Stream<List<LocalBill>> watchAllBills({String? userEmail}) {
    final query = select(localBills)..where((b) => b.deletedAt.isNull());
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((b) => b.userEmail.equals(normalized));
    }
    return (query
          ..orderBy([
            (b) => OrderingTerm.asc(b.dueDate),
            (b) => OrderingTerm.asc(b.id),
          ]))
        .watch();
  }

  /// Busca um boleto pelo ID local
  Future<LocalBill?> getBillById(int billId) {
    return (select(localBills)..where((b) => b.id.equals(billId)))
        .getSingleOrNull();
  }

  /// Inserção de novo boleto garantindo `clientUuid` e `updatedAt` (T013)
  Future<int> insertBill(LocalBillsCompanion entry) {
    final now = DateTime.now();
    final hasUuid =
        entry.clientUuid.present && entry.clientUuid.value.trim().isNotEmpty;
    final companion = entry.copyWith(
      clientUuid:
          hasUuid ? entry.clientUuid : Value(generateClientUuid()),
      updatedAt:
          entry.updatedAt.present ? entry.updatedAt : Value(now),
    );
    return into(localBills).insert(companion);
  }

  /// Atualização de boleto existente por ID marcando `isSynced = false` e `updatedAt = now` (T013)
  Future<int> updateBill(int billId, LocalBillsCompanion entry) {
    final now = DateTime.now();
    final companion = entry.copyWith(
      isSynced: entry.isSynced.present ? entry.isSynced : const Value(false),
      updatedAt: entry.updatedAt.present ? entry.updatedAt : Value(now),
    );
    return (update(localBills)..where((b) => b.id.equals(billId)))
        .write(companion);
  }

  /// Exclusão de boleto por ID (suporta soft delete por padrão para sincronização na nuvem) (T013)
  Future<int> deleteBillById(int billId, {bool softDelete = true}) {
    if (softDelete) {
      final now = DateTime.now();
      return (update(localBills)..where((b) => b.id.equals(billId))).write(
        LocalBillsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
    }
    return (delete(localBills)..where((b) => b.id.equals(billId))).go();
  }

  /// Marca um boleto como sincronizado com o backend
  Future<bool> markBillAsSynced(int billId) {
    return (update(localBills)..where((b) => b.id.equals(billId)))
        .write(const LocalBillsCompanion(isSynced: Value(true)))
        .then((rows) => rows > 0);
  }

  /// Dá baixa em um boleto de forma atômica (`payBillAndCreateTransaction`) (T013):
  /// 1. Marca o boleto como `'paid'` com `paidAt = now`;
  /// 2. Insere a despesa em `LocalTransactions` (`paymentMethod = 'Boleto'`) SOMENTE quando
  ///    `isCreditCardCharge == false`, evitando subtrair em duplicidade do saldo líquido (FR-011b);
  /// 3. Se `isRecurring == true`, agenda automaticamente o boleto pendente do mês seguinte.
  Future<PayBillResult> payBillAndCreateTransaction(
    int billId, {
    DateTime? paidAt,
  }) async {
    return transaction(() async {
      final bill = await getBillById(billId);
      if (bill == null || bill.deletedAt != null) {
        throw StateError('Boleto não encontrado para baixa (id: $billId).');
      }

      if (bill.status.toLowerCase() == 'paid') {
        return PayBillResult(
          paidBillId: bill.id,
          isCreditCardCharge: bill.isCreditCardCharge,
          createdTransactionId: bill.linkedTransactionId,
          createdTransactionUuid: bill.linkedTxUuid,
        );
      }

      final paymentTimestamp = paidAt ?? DateTime.now();
      int? createdTxId;
      String? createdTxUuid;

      // FR-011 / FR-011b: Apenas boletos convencionais (`!isCreditCardCharge`) geram saída
      // de caixa em `LocalTransactions`; itens embutidos na fatura do cartão não reduzem o saldo 2x.
      if (!bill.isCreditCardCharge) {
        createdTxUuid = generateClientUuid();
        createdTxId = await into(localTransactions).insert(
          LocalTransactionsCompanion.insert(
            clientUuid: Value(createdTxUuid),
            userEmail: Value(bill.userEmail),
            description: bill.description,
            amount: bill.amount,
            date: paymentTimestamp,
            type: 'expense',
            category: bill.category,
            paymentMethod: const Value('Boleto'),
            creditCardUuid: Value(bill.creditCardUuid),
            isSynced: const Value(false),
            updatedAt: Value(paymentTimestamp),
          ),
        );
      }

      await (update(localBills)..where((b) => b.id.equals(bill.id))).write(
        LocalBillsCompanion(
          status: const Value('paid'),
          paidAt: Value(paymentTimestamp),
          linkedTransactionId: Value(createdTxId),
          linkedTxUuid: Value(createdTxUuid),
          isSynced: const Value(false),
          updatedAt: Value(paymentTimestamp),
        ),
      );

      int? nextRecurringBillId;
      if (bill.isRecurring) {
        final nextDueDate = _calculateNextMonthDueDate(bill.dueDate);
        nextRecurringBillId = await into(localBills).insert(
          LocalBillsCompanion.insert(
            clientUuid: Value(generateClientUuid()),
            userEmail: Value(bill.userEmail),
            description: bill.description,
            amount: bill.amount,
            dueDate: nextDueDate,
            category: bill.category,
            barcode: Value(bill.barcode),
            isRecurring: const Value(true),
            isCreditCardCharge: Value(bill.isCreditCardCharge),
            creditCardUuid: Value(bill.creditCardUuid),
            status: const Value('pending'),
            isSynced: const Value(false),
            updatedAt: Value(paymentTimestamp),
          ),
        );
      }

      return PayBillResult(
        paidBillId: bill.id,
        isCreditCardCharge: bill.isCreditCardCharge,
        createdTransactionId: createdTxId,
        createdTransactionUuid: createdTxUuid,
        nextRecurringBillId: nextRecurringBillId,
      );
    });
  }

  /// Estorna (desfaz) o pagamento de um boleto já marcado como pago:
  /// 1. Reverte o status do boleto para `pending` (ou `overdue` se já venceu) e limpa `paidAt` / vínculo.
  /// 2. Faz soft-delete da despesa vinculada em `LocalTransactions` (para sincronizar exclusão na nuvem).
  Future<bool> unpayBillAndRevertTransaction(int billId) {
    return transaction(() async {
      final bill = await (select(localBills)..where((b) => b.id.equals(billId)))
          .getSingleOrNull();
      if (bill == null || bill.deletedAt != null || bill.status != 'paid') {
        return false;
      }

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueDayDate =
          DateTime(bill.dueDate.year, bill.dueDate.month, bill.dueDate.day);
      final revertedStatus = dueDayDate.isBefore(today) ? 'overdue' : 'pending';

      // Remove (soft-delete) a despesa vinculada no extrato, se existir
      if (bill.linkedTransactionId != null) {
        await deleteTransactionById(bill.linkedTransactionId!, softDelete: true);
      } else if (bill.linkedTxUuid != null &&
          bill.linkedTxUuid!.trim().isNotEmpty) {
        final linkedTx = await (select(localTransactions)
              ..where(
                (t) =>
                    t.clientUuid.equals(bill.linkedTxUuid!.trim()) &
                    t.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (linkedTx != null) {
          await deleteTransactionById(linkedTx.id, softDelete: true);
        }
      }

      await (update(localBills)..where((b) => b.id.equals(bill.id))).write(
        LocalBillsCompanion(
          status: Value(revertedStatus),
          paidAt: const Value(null),
          linkedTransactionId: const Value(null),
          linkedTxUuid: const Value(null),
          isSynced: const Value(false),
          updatedAt: Value(now),
        ),
      );
      return true;
    });
  }

  /// Inserção de snapshot das 9 métricas financeiras
  Future<int> insertMetricSnapshot(LocalMetricsCompanion entry) {
    return into(localMetrics).insert(entry);
  }

  /// Stream do último snapshot de métricas gravado
  Stream<LocalMetric?> watchLatestMetric({String? userEmail}) {
    final query = select(localMetrics);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((m) => m.userEmail.equals(normalized));
    }
    return (query
          ..orderBy([
            (m) => OrderingTerm.desc(m.calculatedAt),
            (m) => OrderingTerm.desc(m.id),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Inserção de novo insight do agente preditivo
  Future<int> insertAgentInsight(LocalAgentInsightsCompanion entry) {
    return into(localAgentInsights).insert(entry);
  }

  /// Stream do último insight do agente IA gravado
  Stream<LocalAgentInsight?> watchLatestAgentInsight({String? userEmail}) {
    final query = select(localAgentInsights);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((i) => i.userEmail.equals(normalized));
    }
    return (query
          ..orderBy([
            (i) => OrderingTerm.desc(i.createdAt),
            (i) => OrderingTerm.desc(i.id),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Stream de todos os insights do agente IA ordenados por data
  Stream<List<LocalAgentInsight>> watchAllAgentInsights({String? userEmail}) {
    final query = select(localAgentInsights);
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      final normalized = userEmail.trim().toLowerCase();
      query.where((i) => i.userEmail.equals(normalized));
    }
    return (query
          ..orderBy([
            (i) => OrderingTerm.desc(i.createdAt),
            (i) => OrderingTerm.desc(i.id),
          ]))
        .watch();
  }

  /// Garante a persistência inicial do seed padrão na tabela `LocalBudgets` caso esteja vazia
  Future<void> seedDefaultBudgetsIfEmpty({
    int? month,
    int? year,
    String? userEmail,
  }) async {
    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';

    final existing = await (select(localBudgets)
          ..where(
            (b) =>
                b.month.equals(targetMonth) &
                b.year.equals(targetYear) &
                b.userEmail.equals(normalizedEmail),
          ))
        .get();

    if (existing.isNotEmpty) return;

    await batch((b) {
      for (final entry in defaultCategoryBudgets.entries) {
        b.insert(
          localBudgets,
          LocalBudgetsCompanion.insert(
            userEmail: Value(normalizedEmail),
            category: entry.key,
            limitAmount: entry.value,
            month: targetMonth,
            year: targetYear,
          ),
        );
      }
    });
  }

  /// Stream reativa de todas as metas mensais (`LocalBudgets`) com seed padrão
  /// para `Alimentação`, `Moradia`, `Transporte` e `Lazer` (T044)
  Stream<List<LocalBudget>> watchAllBudgets({
    int? month,
    int? year,
    String? userEmail,
  }) {
    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : null;

    final query = select(localBudgets)
      ..where((b) => b.month.equals(targetMonth) & b.year.equals(targetYear));
    if (normalizedEmail != null) {
      query.where((b) => b.userEmail.equals(normalizedEmail));
    }
    query.orderBy([(b) => OrderingTerm.asc(b.id)]);

    return query.watch().map((persistedRows) {
      final byCategory = <String, LocalBudget>{};

      var syntheticId = -1;
      for (final entry in defaultCategoryBudgets.entries) {
        byCategory[entry.key.toLowerCase()] = LocalBudget(
          id: syntheticId--,
          userEmail: normalizedEmail ?? 'marcos.pereira@gastosync.local',
          category: entry.key,
          limitAmount: entry.value,
          month: targetMonth,
          year: targetYear,
        );
      }

      for (final row in persistedRows) {
        final key = row.category.trim().toLowerCase();
        if (row.limitAmount <= 0) {
          // Categoria removida explicitamente pelo usuário
          byCategory.remove(key);
        } else {
          byCategory[key] = row;
        }
      }

      return byCategory.values.toList();
    });
  }

  /// Lista as categorias cujo orçamento foi explicitamente excluído pelo usuário (`limitAmount <= 0`)
  Stream<Set<String>> watchDeletedBudgetCategories({
    int? month,
    int? year,
    String? userEmail,
  }) {
    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;

    final query = select(localBudgets)
      ..where((b) => b.month.equals(targetMonth) & b.year.equals(targetYear));
    if (userEmail != null && userEmail.trim().isNotEmpty) {
      query.where((b) => b.userEmail.equals(userEmail.trim().toLowerCase()));
    }

    return query.watch().map((rows) {
      return {
        for (final r in rows)
          if (r.limitAmount <= 0) r.category.trim().toLowerCase(),
      };
    });
  }

  /// Insere ou atualiza o teto orçamentário mensal de uma categoria (`upsertBudget`) (T044)
  Future<int> upsertBudget({
    required String category,
    required double limitAmount,
    int? month,
    int? year,
    String? userEmail,
  }) async {
    final normalizedCategory = category.trim();
    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';

    final existingRows = await (select(localBudgets)
          ..where(
            (b) =>
                b.month.equals(targetMonth) &
                b.year.equals(targetYear) &
                b.userEmail.equals(normalizedEmail),
          ))
        .get();

    final match = existingRows
        .where(
          (b) =>
              b.category.trim().toLowerCase() ==
              normalizedCategory.toLowerCase(),
        )
        .firstOrNull;

    if (match != null) {
      await (update(localBudgets)..where((b) => b.id.equals(match.id))).write(
        LocalBudgetsCompanion(
          category: Value(normalizedCategory),
          limitAmount: Value(limitAmount),
        ),
      );
      return match.id;
    }

    return into(localBudgets).insert(
      LocalBudgetsCompanion.insert(
        userEmail: Value(normalizedEmail),
        category: normalizedCategory,
        limitAmount: limitAmount,
        month: targetMonth,
        year: targetYear,
      ),
    );
  }

  /// Garante que uma nova categoria criada via transação exista em `LocalBudgets` caso ainda não exista
  Future<void> ensureCategoryBudgetExists(
    String category, {
    double defaultLimit = 500.0,
    int? month,
    int? year,
    String? userEmail,
  }) async {
    final normalized = category.trim();
    if (normalized.isEmpty || normalized.toLowerCase() == 'renda') return;

    final isDefault = defaultCategoryBudgets.keys.any(
      (k) => k.toLowerCase() == normalized.toLowerCase(),
    );
    if (isDefault) return;

    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';

    final existingRows = await (select(localBudgets)
          ..where(
            (b) =>
                b.month.equals(targetMonth) &
                b.year.equals(targetYear) &
                b.userEmail.equals(normalizedEmail),
          ))
        .get();

    final alreadyExists = existingRows.any(
      (b) => b.category.trim().toLowerCase() == normalized.toLowerCase(),
    );

    if (!alreadyExists) {
      await into(localBudgets).insert(
        LocalBudgetsCompanion.insert(
          userEmail: Value(normalizedEmail),
          category: normalized,
          limitAmount: defaultLimit,
          month: targetMonth,
          year: targetYear,
        ),
      );
    }
  }

  /// Remove uma categoria/meta de `LocalBudgets` (marca com `limitAmount = -1` para ocultar inclusive categorias padrão)
  Future<void> deleteBudgetByCategory(
    String category, {
    int? month,
    int? year,
    String? userEmail,
  }) async {
    final normalizedCategory = category.trim();
    final now = DateTime.now();
    final targetMonth = month ?? now.month;
    final targetYear = year ?? now.year;
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';

    final existingRows = await (select(localBudgets)
          ..where(
            (b) =>
                b.month.equals(targetMonth) &
                b.year.equals(targetYear) &
                b.userEmail.equals(normalizedEmail),
          ))
        .get();

    final match = existingRows
        .where(
          (b) =>
              b.category.trim().toLowerCase() ==
              normalizedCategory.toLowerCase(),
        )
        .firstOrNull;

    if (match != null) {
      await (update(localBudgets)..where((b) => b.id.equals(match.id))).write(
        const LocalBudgetsCompanion(
          limitAmount: Value(-1.0),
        ),
      );
      return;
    }

    await into(localBudgets).insert(
      LocalBudgetsCompanion.insert(
        userEmail: Value(normalizedEmail),
        category: normalizedCategory,
        limitAmount: -1.0,
        month: targetMonth,
        year: targetYear,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GESTÃO DE CARTÕES DE CRÉDITO E FAIXA SAUDÁVEL (50% A 80%) (T029 / US5)
  // ---------------------------------------------------------------------------

  /// Garante que o usuário possua ao menos o `Cartão Principal` padrão (limite R$ 1.500, faixa 50%–80%)
  Future<void> seedDefaultCreditCardIfEmpty({String? userEmail}) async {
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';

    final existing = await (select(localCreditCards)
          ..where((c) => c.userEmail.equals(normalizedEmail)))
        .get();

    if (existing.isNotEmpty) return;

    final now = DateTime.now();
    await into(localCreditCards).insert(
      LocalCreditCardsCompanion.insert(
        clientUuid: Value(generateClientUuid()),
        userEmail: Value(normalizedEmail),
        name: 'Cartão Principal',
        limitAmount: 1500.0,
        targetMinPercent: const Value(50.0),
        targetMaxPercent: const Value(80.0),
        dueDay: const Value(10),
        isPrimary: const Value(true),
        isSynced: const Value(false),
        updatedAt: Value(now),
      ),
    );
  }

  /// Stream reativa de todos os cartões de crédito ativos (`deletedAt IS NULL`)
  /// filtrados por conta (`userEmail`) (T029)
  Stream<List<LocalCreditCard>> watchAllCreditCards({String? userEmail}) {
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : null;

    final query = select(localCreditCards);
    if (normalizedEmail != null) {
      query.where((c) => c.userEmail.equals(normalizedEmail));
    }
    query.orderBy([
      (c) => OrderingTerm.desc(c.isPrimary),
      (c) => OrderingTerm.asc(c.id),
    ]);

    return query.watch().map((allRows) {
      return allRows.where((row) => row.deletedAt == null).toList();
    });
  }

  /// Insere ou atualiza um cartão de crédito (`LocalCreditCards`), garantindo unicidade do `isPrimary` (T029)
  Future<int> upsertCreditCard({
    int? id,
    String? clientUuid,
    required String name,
    required double limitAmount,
    double targetMinPercent = 50.0,
    double targetMaxPercent = 80.0,
    int dueDay = 10,
    int? closingDay,
    bool isPrimary = false,
    String? userEmail,
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = (userEmail != null && userEmail.trim().isNotEmpty)
        ? userEmail.trim().toLowerCase()
        : 'marcos.pereira@gastosync.local';
    final now = DateTime.now();
    final safeDueDay = dueDay.clamp(1, 31);
    final safeClosingDay =
        (closingDay ?? (((safeDueDay - 7 - 1) % 28) + 1)).clamp(1, 31);
    final safeMin = targetMinPercent.clamp(0.0, 100.0);
    final safeMax = targetMaxPercent.clamp(safeMin, 100.0);

    return transaction(() async {
      final userCards = await (select(localCreditCards)
            ..where((c) => c.userEmail.equals(normalizedEmail)))
          .get();

      final activeUserCards =
          userCards.where((c) => c.deletedAt == null).toList();

      // Se for o primeiro cartão ativo cadastrado pelo usuário, torna-o Cartão Principal automaticamente
      final effectiveIsPrimary = isPrimary || activeUserCards.isEmpty;

      LocalCreditCard? existingCard;
      if (id != null && id > 0) {
        existingCard = userCards.where((c) => c.id == id).firstOrNull;
      }
      if (existingCard == null &&
          clientUuid != null &&
          clientUuid.trim().isNotEmpty &&
          clientUuid != '00000000-0000-4000-8000-000000000001') {
        existingCard = userCards
            .where((c) => c.clientUuid == clientUuid.trim())
            .firstOrNull;
      }
      if (existingCard == null && id != null && id < 0) {
        existingCard =
            userCards.where((c) => c.isPrimary && c.deletedAt == null).firstOrNull;
      }

      if (effectiveIsPrimary) {
        await (update(localCreditCards)
              ..where((c) => c.userEmail.equals(normalizedEmail)))
            .write(
          const LocalCreditCardsCompanion(
            isPrimary: Value(false),
          ),
        );
      }

      if (existingCard != null) {
        await (update(localCreditCards)
              ..where((c) => c.id.equals(existingCard!.id)))
            .write(
          LocalCreditCardsCompanion(
            name: Value(normalizedName),
            limitAmount: Value(limitAmount),
            targetMinPercent: Value(safeMin),
            targetMaxPercent: Value(safeMax),
            dueDay: Value(safeDueDay),
            closingDay: Value(safeClosingDay),
            isPrimary: Value(effectiveIsPrimary),
            isSynced: const Value(false),
            updatedAt: Value(now),
            deletedAt: const Value(null),
          ),
        );
        return existingCard.id;
      }

      final resolvedUuid = (clientUuid != null &&
              clientUuid.trim().isNotEmpty &&
              clientUuid != '00000000-0000-4000-8000-000000000001')
          ? clientUuid.trim()
          : generateClientUuid();

      return into(localCreditCards).insert(
        LocalCreditCardsCompanion.insert(
          clientUuid: Value(resolvedUuid),
          userEmail: Value(normalizedEmail),
          name: normalizedName,
          limitAmount: limitAmount,
          targetMinPercent: Value(safeMin),
          targetMaxPercent: Value(safeMax),
          dueDay: Value(safeDueDay),
          closingDay: Value(safeClosingDay),
          isPrimary: Value(effectiveIsPrimary),
          isSynced: const Value(false),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Exclui um cartão de crédito por ID (soft delete por padrão) e promove outro cartão a principal se necessário (T029)
  Future<int> deleteCreditCard(
    int cardId, {
    bool softDelete = true,
  }) {
    return transaction(() async {
      final target = await (select(localCreditCards)
            ..where((c) => c.id.equals(cardId)))
          .getSingleOrNull();

      final now = DateTime.now();
      int affected;
      if (softDelete) {
        affected =
            await (update(localCreditCards)..where((c) => c.id.equals(cardId)))
                .write(
          LocalCreditCardsCompanion(
            isPrimary: const Value(false),
            deletedAt: Value(now),
            updatedAt: Value(now),
            isSynced: const Value(false),
          ),
        );
      } else {
        affected =
            await (delete(localCreditCards)..where((c) => c.id.equals(cardId)))
                .go();
      }

      if (target != null && target.clientUuid.trim().isNotEmpty) {
        final deletedUuid = target.clientUuid.trim();
        await (update(localBills)
              ..where((b) => b.creditCardUuid.equals(deletedUuid)))
            .write(
          LocalBillsCompanion(
            creditCardUuid: const Value(null),
            isSynced: const Value(false),
            updatedAt: Value(now),
          ),
        );
        await (update(localTransactions)
              ..where((t) => t.creditCardUuid.equals(deletedUuid)))
            .write(
          LocalTransactionsCompanion(
            creditCardUuid: const Value(null),
            isSynced: const Value(false),
            updatedAt: Value(now),
          ),
        );
      }

      if (target != null && target.isPrimary) {
        final remaining = await (select(localCreditCards)
              ..where((c) => c.userEmail.equals(target.userEmail))
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get();
        final nextActive =
            remaining.where((c) => c.deletedAt == null && c.id != cardId).firstOrNull;
        if (nextActive != null) {
          await (update(localCreditCards)
                ..where((c) => c.id.equals(nextActive.id)))
              .write(
            LocalCreditCardsCompanion(
              isPrimary: const Value(true),
              updatedAt: Value(now),
              isSynced: const Value(false),
            ),
          );
        }
      }

      return affected;
    });
  }

  /// Inicializa tabelas dinâmicas de contas locais e sessão autenticada (persistência 100% SQLite)
  Future<void> initCustomAuthTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_auth_accounts (
        email TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        salt TEXT NOT NULL,
        password_hash TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_auth_session (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        current_email TEXT,
        is_authenticated INTEGER NOT NULL DEFAULT 0,
        jwt_token TEXT
      );
    ''');
    try {
      await customStatement(
        'ALTER TABLE local_auth_session ADD COLUMN jwt_token TEXT;',
      );
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getPersistedAuthAccounts() async {
    await initCustomAuthTables();
    final rows = await customSelect(
      'SELECT email, full_name, salt, password_hash FROM local_auth_accounts',
    ).get();
    return rows.map((r) => r.data).toList();
  }

  Future<void> saveAuthAccount({
    required String email,
    required String fullName,
    required String salt,
    required String passwordHash,
  }) async {
    await initCustomAuthTables();
    await customStatement(
      'INSERT OR REPLACE INTO local_auth_accounts (email, full_name, salt, password_hash) VALUES (?, ?, ?, ?);',
      [email.trim().toLowerCase(), fullName.trim(), salt, passwordHash],
    );
  }

  Future<void> updateAuthPassword({
    required String email,
    required String salt,
    required String passwordHash,
  }) async {
    await initCustomAuthTables();
    await customStatement(
      'UPDATE local_auth_accounts SET salt = ?, password_hash = ? WHERE email = ?;',
      [salt, passwordHash, email.trim().toLowerCase()],
    );
  }

  Future<void> clearAuthSession() async {
    await initCustomAuthTables();
    await customStatement('DELETE FROM local_auth_session;');
  }

  /// Remove a conta local e apaga todos os registros financeiros armazenados localmente (LGPD)
  Future<void> deleteAuthAccountAndLocalData(String email) async {
    await initCustomAuthTables();
    final normalized = email.trim().toLowerCase();
    await customStatement(
      'DELETE FROM local_auth_accounts WHERE email = ?;',
      [normalized],
    );
    await customStatement('DELETE FROM local_auth_session;');
    await delete(localTransactions).go();
    await delete(localBills).go();
    await delete(localCreditCards).go();
    await delete(localBudgets).go();
  }

  Future<void> saveAuthSession({
    required String? currentEmail,
    required bool isAuthenticated,
    String? jwtToken,
  }) async {
    await initCustomAuthTables();
    await customStatement(
      'INSERT OR REPLACE INTO local_auth_session (id, current_email, is_authenticated, jwt_token) VALUES (1, ?, ?, ?);',
      [currentEmail, 0, null],
    );
  }

  Future<Map<String, dynamic>?> getPersistedAuthSession() async {
    return null;
  }
}

/// Provedor Riverpod para a instância do banco de dados Drift
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

/// StreamProvider reativo das metas mensais (`LocalBudgets`) isoladas por conta
final watchBudgetsProvider = StreamProvider<List<LocalBudget>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final email = ref.watch(userProfileProvider.select((p) => p.email));
  return db.watchAllBudgets(userEmail: email);
});

/// StreamProvider reativo das categorias de metas excluídas pelo usuário
final watchDeletedBudgetCategoriesProvider = StreamProvider<Set<String>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final email = ref.watch(userProfileProvider.select((p) => p.email));
  return db.watchDeletedBudgetCategories(userEmail: email);
});

/// StreamProvider reativo dos cartões de crédito (`LocalCreditCards`) isolados por conta (T029)
final watchCreditCardsProvider = StreamProvider<List<LocalCreditCard>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final email = ref.watch(userProfileProvider.select((p) => p.email));
  return db.watchAllCreditCards(userEmail: email);
});
