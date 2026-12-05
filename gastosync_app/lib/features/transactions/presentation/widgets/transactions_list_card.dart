import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/models/transaction.dart';
import 'manual_transaction_form_modal.dart';

class TransactionsListCard extends StatelessWidget {
  const TransactionsListCard({
    super.key,
    required this.filtered,
    required this.currencyFormatter,
    required this.dateFormatter,
    required this.hasActiveSearch,
    required this.hasDateFilter,
    required this.onClearFilters,
    required this.categoryIconBuilder,
    required this.onDeleteTransaction,
  });

  final List<Transaction> filtered;
  final NumberFormat currencyFormatter;
  final DateFormat dateFormatter;
  final bool hasActiveSearch;
  final bool hasDateFilter;
  final VoidCallback onClearFilters;
  final IconData Function(String category, {bool isIncome}) categoryIconBuilder;
  final Future<void> Function(BuildContext context, Transaction tx)
      onDeleteTransaction;

  @override
  Widget build(BuildContext context) {
    if (filtered.isEmpty) {
      return Container(
        key: const Key('transactions_empty_state_card'),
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
                Icons.receipt_long_outlined,
                size: 28,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Nenhuma transação encontrada',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Cadastre receitas ou despesas mesmo sem internet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (hasDateFilter || hasActiveSearch) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: const Text('Limpar filtros'),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      key: const Key('transactions_unified_list_card'),
      decoration: AppTheme.whiteCardDecoration,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const Divider(
          color: AppTheme.cardBorder,
          height: 1,
        ),
        itemBuilder: (context, index) {
          final tx = filtered[index];
          final isIncome = tx.isIncome;
          final iconData = categoryIconBuilder(tx.category, isIncome: isIncome);
          final isCompact = MediaQuery.sizeOf(context).width < 600;

          final syncBadge = Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 2,
            ),
            decoration: tx.isSynced
                ? AppTheme.emeraldBadgeDecoration
                : AppTheme.warningBadgeDecoration,
            child: Text(
              tx.isSynced ? 'Sincronizado' : 'Pendente local',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tx.isSynced
                    ? AppTheme.emeraldDeep
                    : AppTheme.warningDark,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          );

          final amountText = FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '${isIncome ? "+" : "-"} ${currencyFormatter.format(tx.amount)}',
              maxLines: 1,
              style: TextStyle(
                color: isIncome
                    ? AppTheme.emeraldDeep
                    : AppTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          );

          if (isCompact) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isIncome
                              ? AppTheme.emeraldSoftBg
                              : AppTheme.subtleSurface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          iconData,
                          size: 19,
                          color: isIncome
                              ? AppTheme.emeraldDeep
                              : AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${tx.category} · ${tx.paymentMethod} · ${dateFormatter.format(tx.date)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 112),
                        child: amountText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const SizedBox(width: 52),
                      syncBadge,
                      const Spacer(),
                      if (tx.id != null) ...[
                        IconButton(
                          key: Key('edit_transaction_button_${tx.id}'),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppTheme.textSecondary,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Editar transação',
                          onPressed: () {
                            ManualTransactionFormModal.show(
                              context,
                              initialTransaction: tx,
                            );
                          },
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: Key('delete_transaction_button_${tx.id}'),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: AppTheme.textMuted,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Excluir transação',
                          onPressed: () => onDeleteTransaction(context, tx),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                // Ícone temático por categoria
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isIncome
                        ? AppTheme.emeraldSoftBg
                        : AppTheme.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    iconData,
                    size: 20,
                    color: isIncome
                        ? AppTheme.emeraldDeep
                        : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 14),

                // Descrição + Categoria e Data
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                       const SizedBox(height: 3),
                      Text(
                        '${tx.category} · ${tx.paymentMethod} · ${dateFormatter.format(tx.date)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Valor + Badge de status (Sincronizado verde / Pendente local laranja)
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      amountText,
                      const SizedBox(height: 4),
                      syncBadge,
                    ],
                  ),
                ),

                if (tx.id != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    key: Key('edit_transaction_button_${tx.id}'),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: AppTheme.textSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Editar transação',
                    onPressed: () {
                      ManualTransactionFormModal.show(
                        context,
                        initialTransaction: tx,
                      );
                    },
                  ),
                  IconButton(
                    key: Key('delete_transaction_button_${tx.id}'),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppTheme.textMuted,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Excluir transação',
                    onPressed: () => onDeleteTransaction(context, tx),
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
