import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/models/bill.dart';
import '../controllers/transactions_controller.dart';
import 'manual_transaction_form_modal.dart';

class BillsSummarySection extends StatelessWidget {
  const BillsSummarySection({
    super.key,
    required this.bills,
    required this.periodLabel,
    required this.currencyFormatter,
    required this.isDesktop,
  });

  final List<Bill> bills;
  final String periodLabel;
  final NumberFormat currencyFormatter;
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    final totalRealToPay =
        BillCalculations.calculateTotalPendingCashOutflow(bills);
    final totalCreditCardReminders =
        BillCalculations.calculateTotalCreditCardCharges(bills);

    final unpaidCashBills =
        bills.where((b) => !b.isPaid && !b.isCreditCardCharge).toList();
    final overdueCount = unpaidCashBills.where((b) => b.isOverdue()).length;
    final dueTodayCount = unpaidCashBills.where((b) => b.isDueToday()).length;
    final cardReminderCount =
        bills.where((b) => b.isCreditCardCharge && !b.isPaid).length;

    final realToPayCard = Container(
      key: const Key('bills_total_real_to_pay_card'),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.whiteCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.warningBadgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: AppTheme.warningDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'A PAGAR • ${periodLabel.toUpperCase()}',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('add_new_bill_button'),
                onPressed: () => ManualTransactionFormModal.show(
                  context,
                  startInBillMode: true,
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.emeraldDeep,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 15),
                label: const Text(
                  'Novo Boleto',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            currencyFormatter.format(totalRealToPay),
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${unpaidCashBills.length} boleto${unpaidCashBills.length == 1 ? "" : "s"} pendente${unpaidCashBills.length == 1 ? "" : "s"}'
            '${overdueCount > 0 ? " · $overdueCount vencido${overdueCount == 1 ? "" : "s"}" : ""}'
            '${dueTodayCount > 0 ? " · $dueTodayCount vence${dueTodayCount == 1 ? "" : "m"} hoje" : ""}',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );

    final creditCardChargesCard = Container(
      key: const Key('bills_credit_card_charges_card'),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.whiteCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.emeraldSoftBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.credit_card_rounded,
                  size: 18,
                  color: AppTheme.emeraldDeep,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'LEMBRETES NO CARTÃO (INCLUSOS NA FATURA)',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            currencyFormatter.format(totalCreditCardReminders),
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$cardReminderCount cobrança${cardReminderCount == 1 ? "" : "s"} pendente${cardReminderCount == 1 ? "" : "s"} no cartão · Não soma duplicado no total a pagar',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: realToPayCard),
          const SizedBox(width: 16),
          Expanded(child: creditCardChargesCard),
        ],
      );
    }

    return Column(
      children: [
        realToPayCard,
        const SizedBox(height: 12),
        creditCardChargesCard,
      ],
    );
  }
}

class BillsListCard extends StatelessWidget {
  const BillsListCard({
    super.key,
    required this.filteredBills,
    required this.currencyFormatter,
    required this.dateFormatter,
    required this.hasActiveSearch,
    required this.hasDateFilter,
    required this.onClearFilters,
    required this.categoryIconBuilder,
    required this.onCopyBarcode,
    required this.onPayBill,
    required this.onUnpayBill,
    required this.onDeleteBill,
  });

  final List<Bill> filteredBills;
  final NumberFormat currencyFormatter;
  final DateFormat dateFormatter;
  final bool hasActiveSearch;
  final bool hasDateFilter;
  final VoidCallback onClearFilters;
  final IconData Function(String category, {bool isIncome}) categoryIconBuilder;
  final Future<void> Function(BuildContext context, Bill bill) onCopyBarcode;
  final Future<void> Function(BuildContext context, Bill bill) onPayBill;
  final Future<void> Function(BuildContext context, Bill bill) onUnpayBill;
  final Future<void> Function(BuildContext context, Bill bill) onDeleteBill;

  @override
  Widget build(BuildContext context) {
    if (filteredBills.isEmpty) {
      return Container(
        key: const Key('bills_empty_state_card'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        decoration: AppTheme.whiteCardDecoration,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppTheme.subtleSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.event_note_rounded,
                size: 28,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Nenhum boleto ou conta encontrada',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Cadastre suas contas de consumo, aluguel, boletos ou assinaturas fixas do cartão para receber 2 lembretes diários e dar baixa em 1 toque.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('empty_state_add_bill_button'),
              onPressed: () => ManualTransactionFormModal.show(
                context,
                startInBillMode: true,
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.navyDark,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Cadastrar Boleto / Conta'),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const Key('bills_unified_list_card'),
      decoration: AppTheme.whiteCardDecoration,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: filteredBills.length,
        separatorBuilder: (_, _) => const Divider(
          color: AppTheme.cardBorder,
          height: 1,
        ),
        itemBuilder: (context, index) {
          final bill = filteredBills[index];
          final isInstallmentCardBill = bill.isCreditCardCharge &&
              TransactionsController.installmentDescriptionPattern
                  .hasMatch(bill.description.trim());
          final iconData = categoryIconBuilder(bill.category, isIncome: false);
          final isPaid = bill.isPaid;
          final isOverdue = bill.isOverdue();
          final isDueToday = bill.isDueToday();
          final daysUntil = bill.daysUntilDue();

          String dueStatusLabel;
          BoxDecoration statusDecoration;
          Color statusTextColor;

          if (isPaid) {
            dueStatusLabel = 'Pago';
            statusDecoration = AppTheme.emeraldBadgeDecoration;
            statusTextColor = AppTheme.emeraldDeep;
          } else if (isOverdue) {
            dueStatusLabel =
                'Vencido (${daysUntil.abs()}d)';
            statusDecoration = BoxDecoration(
              color: AppTheme.errorColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            );
            statusTextColor = AppTheme.errorColor;
          } else if (isDueToday) {
            dueStatusLabel = 'Vence hoje';
            statusDecoration = AppTheme.warningBadgeDecoration;
            statusTextColor = AppTheme.warningDark;
          } else {
            dueStatusLabel =
                daysUntil <= 3 ? 'Vence em ${daysUntil}d' : 'A vencer';
            statusDecoration = AppTheme.warningBadgeDecoration;
            statusTextColor = AppTheme.warningDark;
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isPaid
                            ? AppTheme.emeraldSoftBg
                            : AppTheme.subtleSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        iconData,
                        size: 20,
                        color: isPaid
                            ? AppTheme.emeraldDeep
                            : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              decoration:
                                  isPaid ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${bill.category} · Vencimento: ${dateFormatter.format(bill.dueDate)}',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: statusDecoration,
                                child: Text(
                                  dueStatusLabel,
                                  style: TextStyle(
                                    color: statusTextColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (bill.isRecurring)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.subtleSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppTheme.cardBorder,
                                    ),
                                  ),
                                  child: const Text(
                                    'Recorrente mensal',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (bill.isCreditCardCharge)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: AppTheme.emeraldBadgeDecoration,
                                  child: const Text(
                                    'Incluso na Fatura do Cartão',
                                    style: TextStyle(
                                      color: AppTheme.emeraldDeep,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          currencyFormatter.format(bill.amount),
                          style: TextStyle(
                            color: isPaid
                                ? AppTheme.emeraldDeep
                                : AppTheme.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (bill.id != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: Key('edit_bill_button_${bill.id}'),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.textSecondary,
                                ),
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Editar boleto',
                                onPressed: () {
                                  ManualTransactionFormModal.show(
                                    context,
                                    initialBill: bill,
                                  );
                                },
                              ),
                              IconButton(
                                key: Key('delete_bill_button_${bill.id}'),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppTheme.textMuted,
                                ),
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Excluir boleto',
                                onPressed: () => onDeleteBill(context, bill),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
                if (bill.hasBarcode || bill.id != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (bill.hasBarcode)
                        OutlinedButton.icon(
                          key: Key('copy_bill_barcode_${bill.id}'),
                          onPressed: () => onCopyBarcode(context, bill),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textPrimary,
                            side: const BorderSide(color: AppTheme.cardBorder),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text(
                            'Copiar Código / PIX',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (!isPaid && bill.id != null && !isInstallmentCardBill)
                        FilledButton.icon(
                          key: Key('pay_bill_button_${bill.id}'),
                          onPressed: () => onPayBill(context, bill),
                          style: FilledButton.styleFrom(
                            backgroundColor: bill.isCreditCardCharge
                                ? AppTheme.navyDark
                                : AppTheme.emeraldPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: Icon(
                            bill.isCreditCardCharge
                                ? Icons.credit_card_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 16,
                          ),
                          label: Text(
                            bill.isCreditCardCharge
                                ? 'Confirmar no Cartão'
                                : 'Dar Baixa / Pagar',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (isPaid && bill.id != null)
                        OutlinedButton.icon(
                          key: Key('unpay_bill_button_${bill.id}'),
                          onPressed: () => onUnpayBill(context, bill),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.errorColor,
                            side: BorderSide(
                              color: AppTheme.errorColor.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.undo_rounded, size: 15),
                          label: const Text(
                            'Estornar pagamento',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

}
