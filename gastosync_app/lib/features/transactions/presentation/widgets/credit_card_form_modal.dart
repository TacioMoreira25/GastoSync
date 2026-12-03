import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/brl_currency_formatter.dart';
import '../../../planning/domain/models/credit_card_model.dart';
import '../../domain/models/bill.dart';
import '../controllers/transactions_controller.dart';

@immutable
class CreditCardFormResult {
  const CreditCardFormResult({
    required this.clientUuid,
    required this.name,
    this.deleted = false,
  });

  final String clientUuid;
  final String name;
  final bool deleted;
}

/// Modal unificado e responsivo (Dialog no Web/Tablet, BottomSheet no Mobile)
/// para cadastro e edição de Cartão de Crédito em todo o app.
class CreditCardFormModal extends ConsumerStatefulWidget {
  const CreditCardFormModal({
    this.existing,
    this.defaultPrimary = false,
    super.key,
  });

  final CreditCard? existing;
  final bool defaultPrimary;

  static Future<CreditCardFormResult?> show(
    BuildContext context, {
    CreditCard? existing,
    bool defaultPrimary = false,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 600) {
      return showDialog<CreditCardFormResult>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: AppTheme.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: CreditCardFormModal(
              existing: existing,
              defaultPrimary: defaultPrimary,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<CreditCardFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final mq = MediaQuery.of(ctx);
        final bottomInset = math.max(
          mq.viewInsets.bottom,
          mq.viewPadding.bottom,
        );
        final maxHeight = math.max(
          280.0,
          mq.size.height - mq.viewPadding.top - 16,
        );
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: CreditCardFormModal(
              existing: existing,
              defaultPrimary: defaultPrimary,
            ),
          ),
        );
      },
    );
  }

  @override
  ConsumerState<CreditCardFormModal> createState() =>
      _CreditCardFormModalState();
}

class _CreditCardFormModalState extends ConsumerState<CreditCardFormModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _limitController;
  late final TextEditingController _closingDayController;
  late final TextEditingController _dueDayController;
  late bool _isPrimary;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _limitController = TextEditingController(
      text: existing != null
          ? BrlCurrencyInputFormatter.formatValue(existing.limitAmount)
          : '',
    );
    _closingDayController = TextEditingController(
      text: (existing?.closingDay ?? 3).toString(),
    );
    _dueDayController = TextEditingController(
      text: (existing?.dueDay ?? 10).toString(),
    );
    _isPrimary = existing?.isPrimary ?? widget.defaultPrimary;

    _nameController.addListener(_onPreviewChanged);
    _limitController.addListener(_onPreviewChanged);
    _closingDayController.addListener(_onPreviewChanged);
    _dueDayController.addListener(_onPreviewChanged);
  }

  void _onPreviewChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController
      ..removeListener(_onPreviewChanged)
      ..dispose();
    _limitController
      ..removeListener(_onPreviewChanged)
      ..dispose();
    _closingDayController
      ..removeListener(_onPreviewChanged)
      ..dispose();
    _dueDayController
      ..removeListener(_onPreviewChanged)
      ..dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String labelText,
    String? hintText,
    String? prefixText,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixText: prefixText,
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: AppTheme.subtleSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppTheme.emeraldPrimary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppTheme.errorColor,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
    );
  }

  Future<void> _save() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final existing = widget.existing;
      final trimmedName = _nameController.text.trim();
      final limit = BrlCurrencyInputFormatter.parseValue(_limitController.text);
      final closingDay =
          (int.tryParse(_closingDayController.text.trim()) ?? 3).clamp(1, 31);
      final dueDay =
          (int.tryParse(_dueDayController.text.trim()) ?? 10).clamp(1, 31);
      final resolvedUuid = (existing != null &&
              existing.clientUuid.trim().isNotEmpty)
          ? existing.clientUuid
          : AppDatabase.generateClientUuid();

      await ref.read(transactionsControllerProvider).upsertCreditCard(
            id: existing?.id,
            clientUuid: resolvedUuid,
            name: trimmedName,
            limitAmount: limit,
            targetMinPercent: existing?.targetMinPercent ?? 50.0,
            targetMaxPercent: existing?.targetMaxPercent ?? 80.0,
            dueDay: dueDay,
            closingDay: closingDay,
            isPrimary: _isPrimary,
          );

      if (!mounted) return;
      Navigator.of(context).pop(
        CreditCardFormResult(
          clientUuid: resolvedUuid,
          name: trimmedName,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _deleteCard() async {
    final existing = widget.existing;
    if (existing == null || existing.id == null || existing.id! <= 0) return;
    if (_isSubmitting) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (confirmCtx) => AlertDialog(
        backgroundColor: AppTheme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text('Apagar cartão?'),
        content: Text(
          'Tem certeza que deseja apagar o cartão "${existing.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(confirmCtx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(confirmCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      final allBills = ref.read(watchBillsProvider).value ?? const <Bill>[];
      final affectedBillsCount = allBills
          .where(
            (b) =>
                !b.isDeleted &&
                b.creditCardUuid != null &&
                b.creditCardUuid!.trim() == existing.clientUuid.trim(),
          )
          .length;

      final messenger = ScaffoldMessenger.of(context);
      await ref
          .read(transactionsControllerProvider)
          .deleteCreditCard(existing.id!);

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            affectedBillsCount > 0
                ? 'Cartão "${existing.name}" apagado. $affectedBillsCount conta(s) ficaram sem cartão — edite-as em Boletos para escolher outro cartão.'
                : 'Cartão "${existing.name}" apagado.',
          ),
        ),
      );
      Navigator.of(context).pop(
        CreditCardFormResult(
          clientUuid: existing.clientUuid,
          name: existing.name,
          deleted: true,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = MediaQuery.sizeOf(context).width < 380 ? 16.0 : 24.0;
    final formatter = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final previewName = _nameController.text.trim().isEmpty
        ? 'Nome do cartão'
        : _nameController.text.trim();
    final previewLimit = BrlCurrencyInputFormatter.parseValue(
      _limitController.text,
    );
    final previewClosing =
        (int.tryParse(_closingDayController.text.trim()) ?? 3).clamp(1, 31);
    final previewDue =
        (int.tryParse(_dueDayController.text.trim()) ?? 10).clamp(1, 31);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        20,
        horizontalPadding,
        24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabeçalho
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.emeraldSoftBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.credit_card_rounded,
                    color: AppTheme.emeraldDeep,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CARTÃO DE CRÉDITO',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isEditing ? 'Editar Cartão' : 'Novo Cartão',
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Acompanhe limite, fechamento e vencimento das faturas.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Pré-visualização visual dinâmica do cartão (Navy #0F172A)
            Container(
              key: const Key('credit_card_form_preview_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.navyDark,
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.navyDark, Color(0xFF1E293B)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.navyDark.withValues(alpha: 0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.contactless_rounded,
                        color: AppTheme.emeraldPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          previewName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _nameController.text.trim().isEmpty
                                ? Colors.white60
                                : Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_isPrimary)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.emeraldPrimary.withValues(
                              alpha: 0.2,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppTheme.emeraldPrimary.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          child: const Text(
                            'Principal',
                            style: TextStyle(
                              color: AppTheme.emeraldPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      runAlignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LIMITE TOTAL',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              previewLimit > 0
                                  ? formatter.format(previewLimit)
                                  : 'R\$ 0,00',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Fecha dia $previewClosing • Vence dia $previewDue',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Nome / Apelido do Cartão
            TextFormField(
              key: const Key('credit_card_form_name_field'),
              controller: _nameController,
              autofocus: false,
              enabled: !_isSubmitting,
              textCapitalization: TextCapitalization.words,
              decoration: _fieldDecoration(
                labelText: 'Nome / Apelido do Cartão',
                hintText: 'Ex: Nubank, Itaú, Inter...',
                prefixIcon: const Icon(
                  Icons.badge_outlined,
                  size: 19,
                  color: AppTheme.textMuted,
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Informe o nome do cartão.'
                  : null,
            ),
            const SizedBox(height: 14),

            // Limite Total (R$)
            TextFormField(
              key: const Key('credit_card_form_limit_field'),
              controller: _limitController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.number,
              inputFormatters: [BrlCurrencyInputFormatter()],
              decoration: _fieldDecoration(
                labelText: 'Limite Total do Cartão',
                hintText: '0,00',
                prefixText: 'R\$ ',
                prefixIcon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 19,
                  color: AppTheme.textMuted,
                ),
              ),
              validator: (v) =>
                  BrlCurrencyInputFormatter.parseValue(v ?? '') <= 0
                      ? 'Informe um limite maior que zero.'
                      : null,
            ),
            const SizedBox(height: 14),

            // Ciclo da Fatura (Fechamento e Vencimento)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    key: const Key('credit_card_form_closing_day_field'),
                    controller: _closingDayController,
                    enabled: !_isSubmitting,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: _fieldDecoration(
                      labelText: 'Dia de fechamento',
                      hintText: '1 a 31',
                      prefixIcon: const Icon(
                        Icons.lock_clock_outlined,
                        size: 18,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    validator: (v) {
                      final day = int.tryParse((v ?? '').trim());
                      if (day == null || day < 1 || day > 31) {
                        return 'Dia inválido (1–31).';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('credit_card_form_due_day_field'),
                    controller: _dueDayController,
                    enabled: !_isSubmitting,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: _fieldDecoration(
                      labelText: 'Dia de vencimento',
                      hintText: '1 a 31',
                      prefixIcon: const Icon(
                        Icons.event_available_outlined,
                        size: 18,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    validator: (v) {
                      final day = int.tryParse((v ?? '').trim());
                      if (day == null || day < 1 || day > 31) {
                        return 'Dia inválido (1–31).';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Switch "Definir como Cartão Principal"
            Material(
              color: AppTheme.subtleSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppTheme.cardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                key: const Key('credit_card_form_primary_switch'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                title: const Text(
                  'Definir como Cartão Principal',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Selecionado por padrão nas compras no crédito',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
                value: _isPrimary,
                activeThumbColor: Colors.white,
                activeTrackColor: AppTheme.emeraldPrimary,
                onChanged: _isSubmitting
                    ? null
                    : (v) => setState(() => _isPrimary = v),
              ),
            ),
            const SizedBox(height: 20),

            // Botão primário largo esmeralda
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('credit_card_form_save_button'),
                onPressed: _isSubmitting ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.emeraldPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isEditing ? 'Salvar Alterações' : 'Cadastrar Cartão',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            if (_isEditing &&
                widget.existing!.id != null &&
                widget.existing!.id! > 0) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  key: const Key('credit_card_form_delete_button'),
                  onPressed: _isSubmitting ? null : _deleteCard,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text(
                    'Apagar cartão',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
