import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/layout/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../planning/domain/models/credit_card_model.dart';
import '../../domain/models/bill.dart';
import '../../domain/models/transaction.dart';
import '../controllers/transactions_controller.dart';
import 'credit_card_form_modal.dart';
import 'manual_transaction_form_modal.dart';

/// Constrói os slivers da aba de Cartões & Faturas para serem usados diretamente
/// dentro do `CustomScrollView` principal da tela de Transações, evitando
/// conflito de scroll aninhado no `ReorderableDragStartListener` em telas touch.
List<Widget> buildCreditCardsInvoiceSlivers({
  required BuildContext context,
  required List<CreditCard> cards,
  required List<String> customCardOrder,
  required ValueChanged<List<String>> onReorderCards,
  bool isReordering = false,
  VoidCallback? onToggleReordering,
  required List<Transaction> transactions,
  required List<Bill> bills,
  required DateTime referenceDate,
  required String periodLabel,
  required NumberFormat currencyFormatter,
  required DateFormat dateFormatter,
  required Future<void> Function(
    BuildContext context, {
    required CreditCard card,
    required String monthKey,
    required double? currentOverride,
  }) onShowInvoiceOverrideDialog,
}) {
  final orderedCards = sortCreditCardsByOrder(cards, customCardOrder);
  final summaries = CreditCardUsageSummary.calculateAll(
    cards: orderedCards,
    transactions: transactions,
    bills: bills,
    referenceDate: referenceDate,
  );

  if (summaries.isEmpty) {
    return [
      SliverToBoxAdapter(
        child: Container(
          key: const Key('transactions_cards_empty_state'),
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: AppTheme.whiteCardDecoration,
          child: Column(
            children: [
              const Icon(
                Icons.credit_card_outlined,
                size: 40,
                color: AppTheme.textMuted,
              ),
              const SizedBox(height: 10),
              const Text(
                'Nenhum cartão cadastrado ainda',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Cadastre um cartão ao lançar uma compra no crédito ou em Planejamento para acompanhar suas faturas aqui.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('transactions_new_credit_card_button'),
                onPressed: () => CreditCardFormModal.show(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.navyDark,
                  backgroundColor: AppTheme.cardSurface,
                  side: const BorderSide(color: AppTheme.cardBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_card_rounded, size: 18),
                label: const Text(
                  'Novo Cartão de Crédito',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  final refMonthKey = CreditCard.formatYearMonth(referenceDate);

  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('transactions_new_credit_card_button'),
                onPressed: () => CreditCardFormModal.show(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.navyDark,
                  backgroundColor: AppTheme.cardSurface,
                  side: const BorderSide(color: AppTheme.cardBorder),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_card_rounded, size: 18),
                label: const Text(
                  'Novo Cartão de Crédito',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (summaries.length > 1 && onToggleReordering != null) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('transactions_toggle_reorder_cards_button'),
                onPressed: onToggleReordering,
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      isReordering ? Colors.white : AppTheme.navyDark,
                  backgroundColor:
                      isReordering ? AppTheme.navyDark : AppTheme.cardSurface,
                  side: BorderSide(
                    color: isReordering
                        ? AppTheme.navyDark
                        : AppTheme.cardBorder,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  isReordering
                      ? Icons.check_rounded
                      : Icons.swap_vert_rounded,
                  size: 18,
                ),
                label: Text(
                  isReordering ? 'Concluir' : 'Reordenar',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    if (isReordering) ...[
      SliverToBoxAdapter(
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.emeraldPrimary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.emeraldPrimary.withValues(alpha: 0.25),
            ),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.drag_indicator_rounded,
                size: 18,
                color: AppTheme.emeraldDeep,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Segure e arraste pelo ícone à direita para definir a ordem dos cartões.',
                  style: TextStyle(
                    color: AppTheme.emeraldDeep,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverReorderableList(
        itemCount: summaries.length,
        proxyDecorator: (child, index, animation) {
          return Material(
            elevation: 8,
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.emeraldPrimary,
                  width: 1.5,
                ),
              ),
              child: child,
            ),
          );
        },
        onReorderItem: (oldIndex, newIndex) {
          final uuids = orderedCards.map((c) => c.clientUuid).toList();
          final item = uuids.removeAt(oldIndex);
          uuids.insert(newIndex, item);
          onReorderCards(uuids);
        },
        itemBuilder: (context, index) {
          final summary = summaries[index];
          return _CompactReorderableCreditCardTile(
            key: Key(
              'transactions_reorder_card_${summary.card.id ?? summary.card.name}',
            ),
            index: index,
            summary: summary,
            currencyFormatter: currencyFormatter,
          );
        },
      ),
    ] else
      SliverList.builder(
        itemCount: summaries.length,
        itemBuilder: (context, index) {
          final summary = summaries[index];
          return _CreditCardInvoiceItem(
            key: Key(
              'transactions_card_invoice_${summary.card.id ?? summary.card.name}',
            ),
            index: index,
            totalCards: summaries.length,
            summary: summary,
            allCards: cards,
            transactions: transactions,
            bills: bills,
            referenceDate: referenceDate,
            refMonthKey: refMonthKey,
            periodLabel: periodLabel,
            currencyFormatter: currencyFormatter,
            dateFormatter: dateFormatter,
            onShowInvoiceOverrideDialog: onShowInvoiceOverrideDialog,
          );
        },
      ),
  ];
}

List<CreditCard> sortCreditCardsByOrder(
  List<CreditCard> cards,
  List<String> customCardOrder,
) {
  final orderedCards = List<CreditCard>.from(cards);
  if (customCardOrder.isNotEmpty) {
    orderedCards.sort((a, b) {
      final idxA = customCardOrder.indexOf(a.clientUuid);
      final idxB = customCardOrder.indexOf(b.clientUuid);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return 0;
    });
  }
  return orderedCards;
}

class _CreditCardInvoiceItem extends StatelessWidget {
  const _CreditCardInvoiceItem({
    super.key,
    required this.index,
    required this.totalCards,
    required this.summary,
    required this.allCards,
    required this.transactions,
    required this.bills,
    required this.referenceDate,
    required this.refMonthKey,
    required this.periodLabel,
    required this.currencyFormatter,
    required this.dateFormatter,
    required this.onShowInvoiceOverrideDialog,
  });

  final int index;
  final int totalCards;
  final CreditCardUsageSummary summary;
  final List<CreditCard> allCards;
  final List<Transaction> transactions;
  final List<Bill> bills;
  final DateTime referenceDate;
  final String refMonthKey;
  final String periodLabel;
  final NumberFormat currencyFormatter;
  final DateFormat dateFormatter;
  final Future<void> Function(
    BuildContext context, {
    required CreditCard card,
    required String monthKey,
    required double? currentOverride,
  }) onShowInvoiceOverrideDialog;

  @override
  Widget build(BuildContext context) {
    final card = summary.card;
    final cardUuid = card.clientUuid.trim();
    final acceptUnassigned = card.isPrimary ||
        (!allCards.any((c) => c.isPrimary) && allCards.first.id == card.id);

    bool matchesCard(String? itemCardUuid) {
      final norm = itemCardUuid?.trim() ?? '';
      if (norm.isEmpty) return acceptUnassigned;
      return cardUuid.isNotEmpty && norm == cardUuid;
    }

    final cycle = card.invoiceCycleForMonth(referenceDate);
    final cardTransactions = transactions.where((tx) {
      if (tx.isDeleted || !tx.isExpense) return false;
      if (tx.date.isBefore(cycle.start) || tx.date.isAfter(cycle.end)) {
        return false;
      }
      final lower = tx.paymentMethod.trim().toLowerCase();
      final isCredit = lower == 'crédito' ||
          lower == 'credito' ||
          lower == 'cartão de crédito' ||
          lower == 'cartao de credito';
      return isCredit && matchesCard(tx.creditCardUuid);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final cardBills = bills.where((b) {
      if (b.isDeleted || !b.isCreditCardCharge) return false;
      if (b.dueDate.isBefore(cycle.start) || b.dueDate.isAfter(cycle.end)) {
        return false;
      }
      return matchesCard(b.creditCardUuid);
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final now = DateTime.now();
    final isFutureMonth = now.isBefore(cycle.start);

    bool isAlreadyOnInvoice(Bill b) =>
        b.isPaid ||
        (b.isCreditCardCharge &&
            TransactionsController.installmentDescriptionPattern
                .hasMatch(b.description.trim()));

    final launchedAmount =
        cardTransactions.fold<double>(0.0, (s, tx) => s + tx.amount) +
            cardBills
                .where(isAlreadyOnInvoice)
                .fold<double>(0.0, (s, b) => s + b.amount);
    final plannedAmount = cardBills
        .where((b) => !isAlreadyOnInvoice(b))
        .fold<double>(0.0, (s, b) => s + b.amount);
    final allCardBillsForMonth = cardBills;
    final closingDay = card.closingDay;

    final progress = card.limitAmount > 0
        ? (summary.totalCommittedLimit / card.limitAmount).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.whiteCardDecoration,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.navyDark.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.credit_card_rounded,
                  size: 18,
                  color: AppTheme.navyDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            card.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (card.isPrimary) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: AppTheme.emeraldBadgeDecoration,
                            child: const Text(
                              'Principal',
                              style: TextStyle(
                                color: AppTheme.emeraldDeep,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Fatura de $periodLabel • Fecha dia $closingDay • Vence dia ${card.dueDay}',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currencyFormatter.format(summary.totalUsedAmount),
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'de ${currencyFormatter.format(card.limitAmount)}',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              if (card.id != null && card.id! > 0) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: Key('transactions_edit_card_${card.id}'),
                  tooltip: 'Editar cartão',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                  onPressed: () => CreditCardFormModal.show(
                    context,
                    existing: card,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (!isFutureMonth) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppTheme.subtleSurface,
                valueColor: AlwaysStoppedAnimation<Color>(
                  summary.isLimitExceeded
                      ? AppTheme.errorColor
                      : (summary.isAboveHealthyCeiling
                          ? AppTheme.warningAmber
                          : AppTheme.emeraldPrimary),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Limite disponível: ${currencyFormatter.format(summary.remainingTotalLimit)}',
                  style: TextStyle(
                    color: summary.remainingTotalLimit <= 0
                        ? AppTheme.errorColor
                        : AppTheme.emeraldDeep,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${summary.utilizationPercent.toStringAsFixed(0)}% usado',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Text(
            summary.futureInstallmentsAmount > 0
                ? 'Fatura: ${currencyFormatter.format(summary.totalUsedAmount)} • Parcelas futuras no limite: ${currencyFormatter.format(summary.futureInstallmentsAmount)}'
                : 'Já lançado: ${currencyFormatter.format(launchedAmount)} • Previsto no ciclo: ${currencyFormatter.format(plannedAmount)}',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => onShowInvoiceOverrideDialog(
                  context,
                  card: card,
                  monthKey: refMonthKey,
                  currentOverride: summary.manualInvoiceAmount,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.navyDark,
                  side: const BorderSide(color: AppTheme.cardBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.edit_note_rounded, size: 16),
                label: Text(
                  summary.hasManualInvoice
                      ? 'Ajustar fatura informada'
                      : 'Informar valor da fatura',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 6),
            initiallyExpanded: false,
            title: Text(
              'Itens inclusos nesta fatura (${cardTransactions.length + allCardBillsForMonth.length})',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            children: [
              if (cardTransactions.isEmpty && allCardBillsForMonth.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Nenhum lançamento ou assinatura vinculada a este cartão neste mês.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (cardTransactions.isNotEmpty ||
                  allCardBillsForMonth.any(isAlreadyOnInvoice)) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'JÁ LANÇADOS NA FATURA',
                      style: TextStyle(
                        color: AppTheme.emeraldDeep,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                ...cardTransactions.map(
                  (tx) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.shopping_bag_outlined,
                      size: 18,
                      color: AppTheme.emeraldPrimary,
                    ),
                    title: Text(
                      tx.description,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${tx.category} • ${dateFormatter.format(tx.date)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Text(
                      currencyFormatter.format(tx.amount),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => ManualTransactionFormModal.show(
                      context,
                      initialTransaction: tx,
                    ),
                  ),
                ),
                ...allCardBillsForMonth.where(isAlreadyOnInvoice).map(
                      (b) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: AppTheme.emeraldPrimary,
                        ),
                        title: Text(
                          b.description,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Na fatura • ${dateFormatter.format(b.dueDate)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          currencyFormatter.format(b.amount),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onTap: () => ManualTransactionFormModal.show(
                          context,
                          initialBill: b,
                        ),
                      ),
                    ),
              ],
              if (allCardBillsForMonth.any((b) => !isAlreadyOnInvoice(b))) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'PREVISTO (AINDA VAI ENTRAR / VENCER)',
                      style: TextStyle(
                        color: AppTheme.warningDark,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                ...allCardBillsForMonth.where((b) => !isAlreadyOnInvoice(b)).map(
                      (b) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: AppTheme.warningAmber,
                        ),
                        title: Text(
                          b.description,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Previsto • Vence ${dateFormatter.format(b.dueDate)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          currencyFormatter.format(b.amount),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onTap: () => ManualTransactionFormModal.show(
                          context,
                          initialBill: b,
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _CompactReorderableCreditCardTile extends StatelessWidget {
  const _CompactReorderableCreditCardTile({
    super.key,
    required this.index,
    required this.summary,
    required this.currencyFormatter,
  });

  final int index;
  final CreditCardUsageSummary summary;
  final NumberFormat currencyFormatter;

  @override
  Widget build(BuildContext context) {
    final card = summary.card;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: AppTheme.whiteCardDecoration,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.navyDark.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.credit_card_rounded,
              size: 18,
              color: AppTheme.navyDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        card.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (card.isPrimary) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: AppTheme.emeraldBadgeDecoration,
                        child: const Text(
                          'Principal',
                          style: TextStyle(
                            color: AppTheme.emeraldDeep,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Fatura: ${currencyFormatter.format(summary.totalUsedAmount)} • Limite: ${currencyFormatter.format(card.limitAmount)}',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ReorderableDragStartListener(
            index: index,
            child: const TouchDragHandle(
              tooltip: 'Mover cartão',
            ),
          ),
        ],
      ),
    );
  }
}
