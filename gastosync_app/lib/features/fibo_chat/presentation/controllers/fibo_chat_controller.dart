import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/security/owasp_prompt_sanitizer.dart';
import '../../../auth/domain/auth_provider.dart';
import '../../../dashboard/domain/services/financial_health_engine.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../planning/domain/models/credit_card_model.dart';
import '../../../settings/domain/models/user_profile.dart';
import '../../../transactions/data/repositories/transaction_repository_impl.dart';
import '../../../transactions/domain/models/bill.dart';
import '../../../transactions/domain/models/transaction.dart';
import '../../../transactions/presentation/controllers/transactions_controller.dart';

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;
}

@immutable
class FiboChatState {
  const FiboChatState({
    this.messages = const <ChatMessage>[],
    this.isSending = false,
    this.isAgentOnline = true,
  });

  final List<ChatMessage> messages;
  final bool isSending;
  final bool isAgentOnline;

  bool get hasUserMessages => messages.any((m) => m.isUser);

  FiboChatState copyWith({
    List<ChatMessage>? messages,
    bool? isSending,
    bool? isAgentOnline,
  }) {
    return FiboChatState(
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      isAgentOnline: isAgentOnline ?? this.isAgentOnline,
    );
  }
}

class FiboChatNotifier extends Notifier<FiboChatState> {
  static const String _initialGreeting =
      'Olá! Sou o **Fibo**. Como posso ajudar nas suas finanças hoje?';

  static const String _simplifiedInitialGreeting =
      'Olá! Sou o **Fibo**. Como posso ajudar com suas contas, boletos e gastos hoje?';

  static const String _clearedGreeting =
      'Conversa reiniciada. Como posso ajudar com suas finanças hoje?';

  static const String _simplifiedClearedGreeting =
      'Conversa reiniciada. Pergunte sobre seus boletos, faturas ou gastos!';

  static const List<String> _fallbackAgentBaseUrls = <String>[
    'http://10.0.2.2:8000',
    'http://localhost:8000',
  ];

  @override
  FiboChatState build() {
    // Reinicia a conversa automaticamente quando o usuário entra, sai, troca de conta ou alterna o Modo Simplificado
    ref.watch(
      authProvider.select((a) => a.currentEmail?.trim().toLowerCase()),
    );
    final isSimplifiedMode = ref.watch(
      userProfileProvider.select((p) => p.isSimplifiedMode),
    );
    return FiboChatState(
      messages: [
        ChatMessage(
          text: isSimplifiedMode
              ? _simplifiedInitialGreeting
              : _initialGreeting,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  void clearConversation() {
    final isSimplifiedMode = ref.read(userProfileProvider).isSimplifiedMode;
    state = FiboChatState(
      messages: [
        ChatMessage(
          text: isSimplifiedMode
              ? _simplifiedClearedGreeting
              : _clearedGreeting,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      ],
      isSending: false,
      isAgentOnline: true,
    );
    checkAgentStatus();
  }

  /// Verifica se o serviço de IA está acessível (nuvem Render ou servidor local emulador/host)
  /// e atualiza o indicador Online/Offline do cabeçalho do chat.
  Future<bool> checkAgentStatus() async {
    final dio = ref.read(dioProvider);
    final candidateUrls = <String>[
      dio.options.baseUrl,
      for (final fallback in _fallbackAgentBaseUrls)
        if (fallback != dio.options.baseUrl) fallback,
    ];

    for (final baseUrl in candidateUrls) {
      if (baseUrl.trim().isEmpty) continue;
      try {
        final response = await dio.get<Map<String, dynamic>>(
          '$baseUrl${ApiConstants.agentStatusEndpoint}',
          options: Options(
            sendTimeout: ApiConstants.connectTimeout,
            receiveTimeout: ApiConstants.connectTimeout,
          ),
        );
        if (response.statusCode != null && response.statusCode! < 300) {
          state = state.copyWith(isAgentOnline: true);
          return true;
        }
      } catch (_) {
        try {
          final healthRes = await dio.get<dynamic>(
            '$baseUrl${ApiConstants.healthEndpoint}',
            options: Options(
              sendTimeout: ApiConstants.connectTimeout,
              receiveTimeout: ApiConstants.connectTimeout,
            ),
          );
          if (healthRes.statusCode != null && healthRes.statusCode! < 300) {
            state = state.copyWith(isAgentOnline: true);
            return true;
          }
        } catch (_) {}
      }
    }

    return state.isAgentOnline;
  }

  Future<String?> _postAgentChatWithFallback({
    required String message,
    required List<Map<String, String>> historyPayload,
    required String? financialContext,
  }) async {
    final dio = ref.read(dioProvider);
    final payload = <String, dynamic>{
      'message': message,
      'history': historyPayload,
      'financial_context': ?financialContext,
    };

    final candidateUrls = <String>[
      dio.options.baseUrl,
      dio.options.baseUrl, // 2ª tentativa na URL oficial (suporta wake-up / cold start do Render no Mobile)
      for (final fallback in _fallbackAgentBaseUrls)
        if (fallback != dio.options.baseUrl) fallback,
    ];

    for (final baseUrl in candidateUrls) {
      if (baseUrl.trim().isEmpty) continue;
      try {
        final response = await dio.post<Map<String, dynamic>>(
          '$baseUrl${ApiConstants.agentChatEndpoint}',
          data: payload,
          options: Options(
            sendTimeout: ApiConstants.agentChatTimeout,
            receiveTimeout: ApiConstants.agentChatTimeout,
          ),
        );
        final data = response.data;
        final remoteReply =
            data?['reply'] ?? data?['response'] ?? data?['recommendation'];
        if (remoteReply != null && remoteReply.toString().trim().isNotEmpty) {
          return remoteReply.toString().trim();
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<void> sendMessage(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || state.isSending) return;

    final hasInjection = OwaspPromptSanitizer.containsInjectionAttempt(trimmed);
    final sanitizedText = OwaspPromptSanitizer.sanitize(trimmed);

    // Prepara payload de histórico com até as últimas 8 mensagens anteriores (sem saudação estática nem duplicar a mensagem atual)
    final priorMessages = state.messages
        .where(
          (m) =>
              m.text.isNotEmpty &&
              m.text != _initialGreeting &&
              m.text != _simplifiedInitialGreeting &&
              m.text != _clearedGreeting &&
              m.text != _simplifiedClearedGreeting,
        )
        .toList();
    final recent = priorMessages.length > 8
        ? priorMessages.sublist(priorMessages.length - 8)
        : priorMessages;
    final historyPayload = recent
        .map((m) => <String, String>{
              'role': m.isUser ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();

    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          text: sanitizedText,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      ],
      isSending: true,
    );

    if (hasInjection) {
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            text:
                'Proteção OWASP MASVS ativa: entrada bloqueada por conter padrões suspeitos de Prompt Injection. Envie apenas dúvidas ou lançamentos financeiros.',
            isUser: false,
            timestamp: DateTime.now(),
          ),
        ],
        isSending: false,
      );
      return;
    }

    // Contexto financeiro completo e em tempo real da conta ativa
    final auth = ref.read(authProvider);
    final profile = ref.read(userProfileProvider);
    final activeEmail = (auth.currentEmail ?? profile.email).trim().toLowerCase();
    final db = ref.read(appDatabaseProvider);

    final transactions = ref.read(watchTransactionsProvider).value ??
        await ref
            .read(transactionRepositoryProvider)
            .watchAllTransactions(userEmail: activeEmail)
            .first;

    final rawBills = ref.read(watchBillsProvider).value ??
        (await db.watchAllBills(userEmail: activeEmail).first)
            .map(Bill.fromLocal)
            .toList();
    final bills = rawBills.where((b) => !b.isDeleted).toList();

    final rawCards = ref.read(watchCreditCardsProvider).value ??
        await db.watchAllCreditCards(userEmail: activeEmail).first;
    final creditCards = rawCards.map(CreditCard.fromLocal).toList();

    final budgets = ref.read(watchBudgetsProvider).value ??
        await db.watchAllBudgets(userEmail: activeEmail).first;

    final metrics = ref.read(financialMetricsStreamProvider).value ??
        FinancialHealthEngine.calculate(
          transactions,
          monthlyBaseIncome: profile.monthlyBaseIncome,
        );

    final pendingSyncCount = transactions.where((t) => !t.isSynced).length +
        bills.where((b) => !b.isSynced).length;
    final hasCloudSession =
        (auth.token ?? profile.jwtToken ?? '').trim().isNotEmpty;

    final cardSummaries = CreditCardUsageSummary.calculateAll(
      cards: creditCards,
      transactions: transactions,
      bills: bills,
    );

    final financialContext = buildFinancialContext(
      profile: profile,
      metrics: metrics,
      transactions: transactions,
      bills: bills,
      budgets: budgets,
      cardSummaries: cardSummaries,
      isCloudSession: hasCloudSession,
      isEmailVerified: auth.isEmailVerified,
      pendingSyncCount: pendingSyncCount,
    );

    final remoteReply = await _postAgentChatWithFallback(
      message: sanitizedText,
      historyPayload: historyPayload,
      financialContext: financialContext,
    );

    final bool isOnline = remoteReply != null;
    final String replyText = remoteReply ??
        buildLocalFallbackReply(
          sanitizedText,
          metrics,
          profile,
          bills: bills,
          cardSummaries: cardSummaries,
          budgets: budgets,
          transactions: transactions,
          isCloudSession: hasCloudSession,
          isEmailVerified: auth.isEmailVerified,
          pendingSyncCount: pendingSyncCount,
        );

    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          text: replyText,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      ],
      isSending: false,
      isAgentOnline: isOnline,
    );
  }

  static String _fmtDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  static String _fmtShortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

  static String _billDueUrgency(Bill bill, DateTime referenceDate) {
    final days = bill.daysUntilDue(referenceDate);
    if (days < 0) {
      final abs = days.abs();
      return 'Vencido há ${abs}d';
    }
    if (days == 0) return 'Vence hoje';
    if (days == 1) return 'Vence amanhã';
    return 'Vence em ${days}d';
  }

  /// Monta contexto estruturado da conta respeitando <= 1950 caracteres
  /// (compatível com o limite do backend atual e em evolução) sem omitir
  /// modo da conta, alertas, boletos em aberto, cartões, metas e lançamentos recentes.
  @visibleForTesting
  static String buildFinancialContext({
    required UserProfile profile,
    required FinancialMetrics metrics,
    List<Transaction> transactions = const <Transaction>[],
    List<Bill> bills = const <Bill>[],
    List<LocalBudget> budgets = const <LocalBudget>[],
    List<CreditCardUsageSummary> cardSummaries =
        const <CreditCardUsageSummary>[],
    bool isCloudSession = false,
    bool isEmailVerified = false,
    int pendingSyncCount = 0,
    DateTime? referenceDate,
  }) {
    const int maxContextLength = 1950;
    final now = referenceDate ?? DateTime.now();
    final isSimplified = profile.isSimplifiedMode;

    final effectiveIncome = metrics.totalIncome > 0
        ? metrics.totalIncome
        : profile.monthlyBaseIncome;
    final pendingCashBills =
        BillCalculations.calculateTotalPendingCashOutflow(bills);
    final pendingCardBills =
        BillCalculations.calculateTotalCreditCardCharges(bills);
    final realisticProj = metrics.realisticMonthEndProjection(
      pendingMonthCashBills: pendingCashBills,
      referenceDate: now,
    );

    final openBills = bills.where((b) => !b.isDeleted && !b.isPaid).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final accountModeLabel = isCloudSession
        ? 'Online (sincronizado na nuvem)'
        : 'Offline / Local (somente neste dispositivo)';
    final emailStatus = isEmailVerified ? 'verificado' : 'não verificado';
    final emailAlertStatus = profile.emailBillNotifications
        ? 'e-mail ativo'
        : 'e-mail desativado';

    final accountHeader = isSimplified
        ? '[Contexto da conta de ${profile.fullName} (${profile.email}) | Hoje: ${_fmtDate(now)}]\n'
            'Visão ativa: Modo Simplificado (foco em boletos, faturas e gastos; saldo bancário não é registrado no app) | '
            'Conta: ${profile.accountLabel} | Sincronização: $accountModeLabel | '
            'E-mail: $emailStatus | Pendências sync: $pendingSyncCount | '
            'Alertas boletos: ${profile.reminderTime1} e ${profile.reminderTime2} ($emailAlertStatus)'
        : '[Contexto da conta de ${profile.fullName} (${profile.email}) | Hoje: ${_fmtDate(now)}]\n'
            'Modo de uso: Modo Completo | Conta: ${profile.accountLabel} | '
            'Sincronização: $accountModeLabel | '
            'E-mail: $emailStatus | Pendências sync: $pendingSyncCount | '
            'Alertas boletos: ${profile.reminderTime1} e ${profile.reminderTime2} ($emailAlertStatus) | '
            'Renda base: ${_fmtBrl(profile.monthlyBaseIncome)} | Meta poupança: ${profile.savingsRateTarget.toStringAsFixed(0)}%';

    final summaryLine = isSimplified
        ? 'Gastos lançados no mês: ${_fmtBrl(metrics.totalExpense)} '
            '(Fixas ${_fmtBrl(metrics.fixedExpenses)}, Variáveis ${_fmtBrl(metrics.variableExpenses)}) | '
            'Boletos em aberto: ${openBills.length} (caixa ${_fmtBrl(pendingCashBills)}, cartão ${_fmtBrl(pendingCardBills)})'
        : 'Resumo mês: Renda ${_fmtBrl(effectiveIncome)} | Despesas ${_fmtBrl(metrics.totalExpense)} '
            '(Fixas ${_fmtBrl(metrics.fixedExpenses)}, Variáveis ${_fmtBrl(metrics.variableExpenses)}) | '
            'Saldo ${_fmtBrl(metrics.currentBalance)} | Poupança ${metrics.savingsRate.toStringAsFixed(1)}% | '
            'Comprometimento ${metrics.incomeCommitment.toStringAsFixed(1)}% | '
            'Reserva ${metrics.formattedEmergencyMonths} (${metrics.emergencyReferenceSource} ${_fmtBrl(metrics.emergencyReferenceCost)}/mês) | '
            'Score ${metrics.roundedScore}/100 (${metrics.scoreStatusLabel}) | '
            'Burn Rate ${_fmtBrl(metrics.dailyBurnRate)}/dia | Projeção fim mês ${_fmtBrl(realisticProj)}';

    final billEntries = openBills.take(8).map((b) {
      final tags = <String>[
        if (b.isCreditCardCharge) 'Cartão',
        if (b.isRecurring) 'Recorrente',
      ];
      final suffix = tags.isEmpty ? '' : ' [${tags.join(", ")}]';
      return '${b.description}: ${_fmtBrl(b.amount)} (${_fmtDate(b.dueDate)} · ${_billDueUrgency(b, now)})$suffix';
    }).toList();
    final billsPrefix = openBills.isEmpty
        ? 'Boletos em aberto: nenhum'
        : 'Boletos em aberto (${openBills.length}, caixa ${_fmtBrl(pendingCashBills)}, cartão ${_fmtBrl(pendingCardBills)}): ';

    final cardEntries = cardSummaries
        .take(5)
        .map(
          (s) =>
              '${s.card.name}: ${_fmtBrl(s.totalUsedAmount)}/${_fmtBrl(s.card.limitAmount)} '
              '(${s.utilizationPercent.toStringAsFixed(0)}%, teto ${_fmtBrl(s.card.healthyMaxAmount)}, venc. dia ${s.card.dueDay})',
        )
        .toList();

    final spentByCategory = calculateAdjustedMonthlySpendingByCategory(
      transactions: transactions,
      bills: bills,
      referenceDate: now,
    );
    final budgetMap = <String, LocalBudget>{
      for (final b in budgets) b.category.trim().toLowerCase(): b,
    };
    final orderedCategoryKeys = <String>{
      if (!isSimplified) ...budgetMap.keys,
      ...spentByCategory.keys,
    }.where((k) => k.isNotEmpty && k != 'renda').toList()
      ..sort((a, b) =>
          (spentByCategory[b] ?? 0.0).compareTo(spentByCategory[a] ?? 0.0));
    final budgetEntries = orderedCategoryKeys.take(6).map((key) {
      final budget = budgetMap[key];
      final spent = spentByCategory[key] ?? 0.0;
      final label = budget?.category ?? key;
      if (!isSimplified && budget != null && budget.limitAmount > 0) {
        final pct = (spent / budget.limitAmount) * 100.0;
        return '$label ${_fmtBrl(spent)}/${_fmtBrl(budget.limitAmount)} (${pct.toStringAsFixed(0)}%)';
      }
      return '$label ${_fmtBrl(spent)}';
    }).toList();

    final activeTxs = transactions.where((t) => !t.isDeleted).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final recentTxEntries = activeTxs.take(5).map((t) {
      final sign = t.isIncome ? '+' : '-';
      return '${_fmtShortDate(t.date)} ${t.description} ($sign${_fmtBrl(t.amount)}, ${t.category}/${t.paymentMethod})';
    }).toList();

    final instructionBlock = isSimplified
        ? 'DIRETRIZ: Aja como consultor financeiro inteligente, natural e direto em PT-BR. '
            'PROIBIDO dizer "não temos controle de saldo" ou obviedades como "gastar X eleva despesas para X". '
            'NUNCA invente valores não ditos pelo usuário (se ele só informar o dia que recebe, não invente o valor). '
            'Confronte sempre as datas reais dos boletos (avise se ele errar o dia), analise o fluxo de caixa com bom senso e responda em 2-4 frases naturais ou bullets (•) curtos. '
            'Se faltar saber quanto tem livre ou vai receber, pergunte no final.'
        : 'DIRETRIZ: Aja como consultor financeiro inteligente, natural e direto em PT-BR usando os dados reais acima. '
            'PROIBIDO obviedades ou inventar valores não informados pelo usuário. '
            'Confronte datas reais de boletos e fluxo de caixa. '
            'Responda em 2-4 frases claras ou bullets (•) curtos com nome, data e valor exatos quando houver listas.';

    String compose({
      required int maxBills,
      required int maxCards,
      required int maxBudgets,
      required int maxTxs,
      bool includeSummary = true,
    }) {
      final sections = <String>[accountHeader];
      if (openBills.isEmpty) {
        sections.add(billsPrefix);
      } else {
        final slice = billEntries.take(maxBills).toList();
        final extra = openBills.length - slice.length;
        final moreNote = extra > 0 ? '; +$extra outro(s)' : '';
        sections.add('$billsPrefix${slice.join("; ")}$moreNote');
      }
      if (includeSummary) {
        sections.add(summaryLine);
      }
      if (cardEntries.isEmpty) {
        sections.add('Cartões: nenhum cadastrado');
      } else if (maxCards > 0) {
        sections.add('Cartões: ${cardEntries.take(maxCards).join("; ")}');
      }
      if (budgetEntries.isNotEmpty && maxBudgets > 0) {
        sections.add(
          isSimplified
              ? 'Gastos por categoria no mês: ${budgetEntries.take(maxBudgets).join("; ")}'
              : 'Categorias/Metas do mês: ${budgetEntries.take(maxBudgets).join("; ")}',
        );
      }
      if (recentTxEntries.isNotEmpty && maxTxs > 0) {
        sections.add(
          'Últimos lançamentos: ${recentTxEntries.take(maxTxs).join("; ")}',
        );
      }
      sections.add(instructionBlock);
      return sections.join('\n');
    }

    int bCount = billEntries.length;
    int cCount = cardEntries.length;
    int mCount = budgetEntries.length;
    int tCount = recentTxEntries.length;
    bool withSummary = true;

    String result = compose(
      maxBills: bCount,
      maxCards: cCount,
      maxBudgets: mCount,
      maxTxs: tCount,
      includeSummary: withSummary,
    );

    // Compactação progressiva garantindo <= 1950 chars preservando conta/modo e boletos prioritários
    while (result.length > maxContextLength && tCount > 0) {
      tCount--;
      result = compose(
        maxBills: bCount,
        maxCards: cCount,
        maxBudgets: mCount,
        maxTxs: tCount,
        includeSummary: withSummary,
      );
    }
    while (result.length > maxContextLength && mCount > 0) {
      mCount--;
      result = compose(
        maxBills: bCount,
        maxCards: cCount,
        maxBudgets: mCount,
        maxTxs: tCount,
        includeSummary: withSummary,
      );
    }
    while (result.length > maxContextLength && cCount > 1) {
      cCount--;
      result = compose(
        maxBills: bCount,
        maxCards: cCount,
        maxBudgets: mCount,
        maxTxs: tCount,
        includeSummary: withSummary,
      );
    }
    while (result.length > maxContextLength && bCount > 2) {
      bCount--;
      result = compose(
        maxBills: bCount,
        maxCards: cCount,
        maxBudgets: mCount,
        maxTxs: tCount,
        includeSummary: withSummary,
      );
    }
    if (result.length > maxContextLength) {
      result = compose(
        maxBills: math.min(2, bCount),
        maxCards: math.min(1, cCount),
        maxBudgets: 0,
        maxTxs: 0,
        includeSummary: true,
      );
    }
    if (result.length > maxContextLength) {
      final availableForBody =
          math.max(0, maxContextLength - instructionBlock.length - 5);
      final body = result.substring(0, math.min(availableForBody, result.length));
      return '$body\n$instructionBlock';
    }
    return result;
  }

  static String _fmtBrl(double value) {
    final abs = value.abs();
    final parts = abs.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    final prefix = value < 0 ? '-R\$ ' : 'R\$ ';
    return '$prefix$intPart,${parts[1]}';
  }

  @visibleForTesting
  static String buildLocalFallbackReply(
    String prompt,
    FinancialMetrics? metrics,
    UserProfile profile, {
    List<Bill> bills = const <Bill>[],
    List<CreditCardUsageSummary> cardSummaries =
        const <CreditCardUsageSummary>[],
    List<LocalBudget> budgets = const <LocalBudget>[],
    List<Transaction> transactions = const <Transaction>[],
    bool isCloudSession = false,
    bool isEmailVerified = false,
    int pendingSyncCount = 0,
    DateTime? referenceDate,
  }) {
    final lower = prompt.trim().toLowerCase();
    final now = referenceDate ?? DateTime.now();
    final isSimplified = profile.isSimplifiedMode;

    if (RegExp(
      r'^(oi+|ol[aá]+|opa|e\s*a[ií]|bom\s+dia|boa\s+tarde|boa\s+noite|tudo\s+bem|quem\s+[eé]\s+voc[eê]|o\s+que\s+voc[eê]\s+faz|como\s+funciona)\b',
    ).hasMatch(lower)) {
      return isSimplified
          ? 'Olá, **${profile.firstName}**! Sou o **Fibo**. Como posso ajudar com suas contas, boletos e gastos hoje?'
          : 'Olá, **${profile.firstName}**! Sou o **Fibo**. Qual dúvida financeira vamos resolver agora?';
    }

    final pendingCashBills =
        BillCalculations.calculateTotalPendingCashOutflow(bills);
    final pendingCardBills =
        BillCalculations.calculateTotalCreditCardCharges(bills);
    final currentExpenses = metrics?.totalExpense ?? 0.0;

    // 1. Boletos e Vencimentos (avaliado ANTES de conta/transações para atender "quais contas vão vencer?" mesmo com 0 transações)
    if (lower.contains('boleto') ||
        lower.contains('venc') ||
        lower.contains('contas a pagar') ||
        lower.contains('a pagar') ||
        (lower.contains('conta') &&
            (lower.contains('pagar') ||
                lower.contains('vencer') ||
                lower.contains('atras') ||
                lower.contains('proxim')))) {
      final openBills = bills.where((b) => !b.isDeleted && !b.isPaid).toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      if (openBills.isEmpty) {
        return '✅ **Nenhum boleto pendente** no momento.';
      }
      final lines = openBills.take(6).map((b) {
        final originTag = b.isCreditCardCharge ? ' · Cartão' : '';
        return '• **${b.description}** — **${_fmtBrl(b.amount)}** (vence ${_fmtDate(b.dueDate)} · ${_billDueUrgency(b, now)}$originTag)';
      }).toList();
      final extraNote = openBills.length > 6
          ? '\n• ... e mais **${openBills.length - 6} boleto(s)**.'
          : '';
      return '### Boletos em aberto (${openBills.length})\n'
          '${lines.join('\n')}$extraNote\n'
          '💡 Total em caixa: **${_fmtBrl(pendingCashBills)}**${pendingCardBills > 0 ? " | No cartão: **${_fmtBrl(pendingCardBills)}**" : ""}.';
    }

    // 2. Modo da Conta, Sincronização, Lembretes e Perfil (avaliado mesmo com 0 transações)
    if (lower.contains('modo') ||
        lower.contains('perfil') ||
        lower.contains('sincroniz') ||
        lower.contains('offline') ||
        lower.contains('online') ||
        lower.contains('nuvem') ||
        lower.contains('lembrete') ||
        lower.contains('alerta') ||
        lower.contains('notifica') ||
        lower.contains('configura') ||
        lower.contains('verificad') ||
        lower.contains('minha conta') ||
        lower.contains('dados da conta') ||
        lower.contains('tipo de conta') ||
        lower.contains('status da conta')) {
      final syncModeText = isCloudSession
          ? '**Online (sincronizado na nuvem)**'
          : '**Offline / Local (somente neste dispositivo)**';
      final appModeText = isSimplified
          ? '**Modo Simplificado** (foco em contas, boletos, faturas e gastos)'
          : '**Modo Completo** (${profile.accountLabel})';
      final emailText =
          isEmailVerified ? 'E-mail verificado ✅' : 'E-mail pendente de verificação';
      final syncText = pendingSyncCount == 0
          ? 'Tudo sincronizado (0 pendências)'
          : '**$pendingSyncCount** item(ns) pendente(s) de sincronização';
      final mailAlertText = profile.emailBillNotifications
          ? 'ativos para **${profile.email}**'
          : 'desativados (apenas no app)';
      return '### Conta & Modo Atual\n'
          '• **Modo de uso:** $appModeText\n'
          '• **Sincronização:** $syncModeText · $syncText\n'
          '• **Titular:** **${profile.fullName}** (${profile.email} · $emailText)\n'
          '• **Alertas de boletos:** **${profile.reminderTime1}** e **${profile.reminderTime2}** ($mailAlertText)'
          '${isSimplified ? "" : "\n• **Renda base:** **${_fmtBrl(profile.monthlyBaseIncome)}** | **Meta poupança:** **${profile.savingsRateTarget.toStringAsFixed(0)}%**"}';
    }

    // 3. No Modo Simplificado: orienta sobre fluxo de contas e vencimentos com naturalidade (sem frases robóticas nem obviedades)
    if (isSimplified) {
      final numberMatch = RegExp(r'(\d+(?:[.,]\d{1,2})?)').firstMatch(lower);
      final openBills = bills.where((b) => !b.isDeleted && !b.isPaid).toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      final billHighlights = openBills
          .take(3)
          .map(
            (b) =>
                '**${b.description}** (${_fmtBrl(b.amount)} em ${_fmtShortDate(b.dueDate)})',
          )
          .join(', ');

      if ((lower.contains('gastar') ||
              lower.contains('comprar') ||
              lower.contains('compra') ||
              lower.contains('cabe')) &&
          numberMatch != null) {
        final simulatedValue =
            double.tryParse(numberMatch.group(1)!.replaceAll(',', '.')) ?? 0.0;
        if (simulatedValue > 0 && simulatedValue != 20.0) {
          final expensesLine = currentExpenses > 0
              ? ' além de **${_fmtBrl(currentExpenses)}** em gastos já lançados neste mês.'
              : '.';
          final billsDetail = openBills.isEmpty
              ? 'Você não tem boletos pendentes no momento'
              : 'Você tem **${_fmtBrl(pendingCashBills)}** em boletos a pagar ($billHighlights)';
          return 'Antes de gastar **${_fmtBrl(simulatedValue)}**, considere seus próximos vencimentos: $billsDetail$expensesLine\n'
              'Se o valor que você tem disponível (ou vai receber antes do vencimento) cobrir essas contas com folga, dá para gastar tranquilo — se quiser a conta exata, me diga quanto tem livre ou vai receber!';
        }
      }

      if (lower.contains('saldo') ||
          lower.contains('renda') ||
          lower.contains('reserva') ||
          lower.contains('emerg') ||
          lower.contains('score') ||
          lower.contains('poupan') ||
          lower.contains('economia') ||
          lower.contains('economizar') ||
          lower.contains('burn') ||
          lower.contains('ritmo')) {
        final expensesSegment = currentExpenses > 0
            ? ' e **${_fmtBrl(currentExpenses)}** em gastos lançados no mês'
            : '';
        final nextBillNote = openBills.isNotEmpty
            ? ' Próximo vencimento: $billHighlights.'
            : '';
        return 'No **Modo Simplificado**, o acompanhamento é focado nos seus **boletos, faturas e gastos**. Você tem **${_fmtBrl(pendingCashBills)}** em boletos em aberto$expensesSegment.$nextBillNote\n'
            '💡 Se quiser acompanhar saldo bancário, reserva e metas, basta mudar para o modo completo na aba **Mais**.';
      }
    }

    // 4. Cartões (disponível mesmo sem transações lançadas)
    if (lower.contains('cartão') ||
        lower.contains('cartao') ||
        lower.contains('limite') ||
        lower.contains('fatura')) {
      if (cardSummaries.isEmpty) {
        return 'Nenhum cartão cadastrado ainda. Adicione o seu em **Transações > Cartões** para monitorar o limite.';
      }
      final lines = cardSummaries.take(4).map((s) {
        final statusEmoji = s.isAboveHealthyCeiling ? '⚠️' : '✅';
        return '• **${s.card.name}:** **${_fmtBrl(s.totalUsedAmount)}** / **${_fmtBrl(s.card.limitAmount)}** (**${s.utilizationPercent.toStringAsFixed(0)}%** · venc. dia ${s.card.dueDay}) $statusEmoji';
      }).toList();
      final main = cardSummaries.first;
      return '### Cartões (${cardSummaries.length})\n'
          '${lines.join('\n')}\n'
          '${main.isAboveHealthyCeiling ? "⚠️ **${main.card.name}** passou do teto saudável de **${main.card.targetMaxPercent.toStringAsFixed(0)}%**." : "💡 Restam **${_fmtBrl(main.remainingHealthyMargin)}** dentro da faixa saudável no cartão principal."}';
    }

    // 5. Orçamentos e Categorias do Mês (disponível mesmo sem transações lançadas)
    if (lower.contains('orçamento') ||
        lower.contains('orcamento') ||
        lower.contains('meta') ||
        lower.contains('categoria') ||
        lower.contains('teto')) {
      final spentByCategory = calculateAdjustedMonthlySpendingByCategory(
        transactions: transactions,
        bills: bills,
        referenceDate: now,
      );
      if (spentByCategory.isEmpty && (isSimplified || budgets.isEmpty)) {
        return isSimplified
            ? 'Ainda não há gastos por categoria neste mês. Registre suas contas ou lançamentos no botão **+**.'
            : 'Você ainda não definiu metas por categoria. Crie em **Planejamento > Orçamentos & Metas**.';
      }
      final budgetMap = <String, LocalBudget>{
        for (final b in budgets) b.category.trim().toLowerCase(): b,
      };
      final keys = <String>{
        if (!isSimplified) ...budgetMap.keys,
        ...spentByCategory.keys,
      }.where((k) => k.isNotEmpty && k != 'renda').toList()
        ..sort((a, b) =>
            (spentByCategory[b] ?? 0.0).compareTo(spentByCategory[a] ?? 0.0));
      final lines = keys.take(6).map((key) {
        final b = budgetMap[key];
        final spent = spentByCategory[key] ?? 0.0;
        final label = b?.category ?? key;
        if (!isSimplified && b != null && b.limitAmount > 0) {
          final pct = (spent / b.limitAmount) * 100.0;
          return '• **$label:** **${_fmtBrl(spent)}** de **${_fmtBrl(b.limitAmount)}** (**${pct.toStringAsFixed(0)}%**)';
        }
        return '• **$label:** **${_fmtBrl(spent)}**';
      }).toList();
      return isSimplified
          ? '### Gastos por Categoria no Mês\n${lines.join('\n')}'
          : '### Categorias & Metas do Mês\n${lines.join('\n')}';
    }

    if (metrics == null || !metrics.hasTransactions) {
      return isSimplified
          ? 'Você está no **Modo Simplificado** e ainda não tem lançamentos registrados (boletos em aberto: **${_fmtBrl(pendingCashBills)}**). Adicione uma conta ou gasto no botão **+**!'
          : 'Você ainda não tem lançamentos registrados. Adicione sua renda ou despesa no botão **+** para eu analisar!';
    }

    // No Modo Simplificado, resumo detalhado, últimos lançamentos e resumo padrão focam apenas em contas e gastos
    if (isSimplified) {
      if (lower.contains('gastei') ||
          lower.contains('onde') ||
          lower.contains('despesa') ||
          lower.contains('lançamento') ||
          lower.contains('lancamento') ||
          lower.contains('recente') ||
          lower.contains('extrato')) {
        final activeTxs = transactions.where((t) => !t.isDeleted).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        final lines = activeTxs.take(5).map((t) {
          final sign = t.isIncome ? '+' : '-';
          return '• **${t.description}** — **$sign${_fmtBrl(t.amount)}** (${_fmtShortDate(t.date)} · ${t.category})';
        }).toList();
        if (lines.isNotEmpty) {
          return '### Últimos Lançamentos (Modo Simplificado)\n${lines.join('\n')}\n💡 Total de gastos no mês: **${_fmtBrl(metrics.totalExpense)}**.';
        }
      }

      return '### Resumo de Contas & Gastos\n'
          '• **Gastos no mês:** **${_fmtBrl(metrics.totalExpense)}** (Fixas: **${_fmtBrl(metrics.fixedExpenses)}** | Variáveis: **${_fmtBrl(metrics.variableExpenses)}**)\n'
          '• **Boletos em aberto:** **${_fmtBrl(pendingCashBills)}** em caixa${pendingCardBills > 0 ? " | **${_fmtBrl(pendingCardBills)}** no cartão" : ""}\n'
          '• **Cartões monitorados:** ${cardSummaries.length}';
    }

    final effectiveIncome = metrics.totalIncome > 0
        ? metrics.totalIncome
        : profile.monthlyBaseIncome;
    final realisticProj = metrics.realisticMonthEndProjection(
      pendingMonthCashBills: pendingCashBills,
      referenceDate: now,
    );
    final totalDays = DateTime(now.year, now.month + 1, 0).day;
    final remainingDays = math.max(1, totalDays - now.day);
    final ceiling =
        effectiveIncome * (1.0 - (profile.savingsRateTarget / 100.0));
    final remainingAllowance = math.max(
      0.0,
      ceiling - metrics.totalExpense - pendingCashBills,
    );
    final dailySuggested = remainingAllowance / remainingDays;

    // 5. Pedido explícito de detalhes
    if (lower.contains('complet') ||
        lower.contains('detalh') ||
        lower.contains('passo a passo')) {
      return '• **Saldo:** ${_fmtBrl(metrics.currentBalance)} | **Score:** ${metrics.roundedScore}/100\n'
          '• **Mês:** ${_fmtBrl(effectiveIncome)} (renda) vs. ${_fmtBrl(metrics.totalExpense)} (gastos)\n'
          '• **Boletos pendentes:** ${_fmtBrl(pendingCashBills)} | **Modo:** ${isCloudSession ? "Online (nuvem)" : "Offline/Local"}\n'
          '• **Meta diária:** até **${_fmtBrl(dailySuggested)}/dia** nos próximos $remainingDays dias.';
    }

    // 6. Maiores gastos / lançamentos recentes
    if (lower.contains('gastei') ||
        lower.contains('onde') ||
        lower.contains('despesa') ||
        lower.contains('lançamento') ||
        lower.contains('lancamento') ||
        lower.contains('recente') ||
        lower.contains('extrato')) {
      final activeTxs = transactions.where((t) => !t.isDeleted).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      final lines = activeTxs.take(5).map((t) {
        final sign = t.isIncome ? '+' : '-';
        return '• **${t.description}** — **$sign${_fmtBrl(t.amount)}** (${_fmtShortDate(t.date)} · ${t.category})';
      }).toList();
      if (lines.isNotEmpty) {
        return '### Últimos Lançamentos\n${lines.join('\n')}\n💡 Total de despesas no mês: **${_fmtBrl(metrics.totalExpense)}**.';
      }
    }

    // 7. Simulação de compra ("posso gastar X?")
    final numberMatch = RegExp(r'(\d+(?:[.,]\d{1,2})?)').firstMatch(lower);
    if ((lower.contains('gastar') ||
            lower.contains('comprar') ||
            lower.contains('compra') ||
            lower.contains('cabe')) &&
        numberMatch != null) {
      final simulatedValue =
          double.tryParse(numberMatch.group(1)!.replaceAll(',', '.')) ?? 0.0;
      if (simulatedValue > 0 && simulatedValue != 20.0) {
        final balanceAfter = metrics.currentBalance - simulatedValue;
        final fits =
            simulatedValue <= remainingAllowance && balanceAfter >= 0;
        return fits
            ? '✅ **Cabe no orçamento!** Seu saldo ficará em **${_fmtBrl(balanceAfter)}** (meta restante: **${_fmtBrl((remainingAllowance - simulatedValue) / remainingDays)}/dia**).'
            : '⚠️ **Pesa no mês.** Sua folga atual é de **${_fmtBrl(remainingAllowance)}** e seu saldo cairia para **${_fmtBrl(balanceAfter)}**.';
      }
    }

    // 8. Burn Rate / Ritmo
    if (lower.contains('burn') || lower.contains('ritmo')) {
      final withinCeiling = ceiling > 0 && realisticProj <= ceiling;
      return '${withinCeiling ? "✅ **Ritmo controlado:**" : "⚠️ **Ritmo elevado:**"} **${_fmtBrl(metrics.dailyBurnRate)}/dia** (projeção de **${_fmtBrl(realisticProj)}** no mês).\n'
          '${effectiveIncome > 0 ? "💡 Gaste até **${_fmtBrl(dailySuggested)}/dia** nos próximos $remainingDays dias." : "💡 Defina sua Renda Base na aba Mais para ver seu limite diário."}';
    }

    // 9. Poupança
    if (lower.contains('poupan') ||
        lower.contains('economia') ||
        lower.contains('economizar')) {
      final targetPct =
          profile.savingsRateTarget > 0 ? profile.savingsRateTarget : 20.0;
      final targetValue = effectiveIncome * (targetPct / 100.0);
      final currentSaved =
          math.max(0.0, effectiveIncome - metrics.totalExpense);
      final displaySavingsPct = math.max(0.0, metrics.savingsRate);

      if (effectiveIncome <= 0) {
        return 'Cadastre sua receita ou **Renda Base** na aba **Mais** para calcular sua meta de **${targetPct.toStringAsFixed(0)}%**.';
      }
      return '💰 **Poupança atual:** **${_fmtBrl(currentSaved)}** (**${displaySavingsPct.toStringAsFixed(0)}%** da renda · meta: **${_fmtBrl(targetValue)}**).\n'
          '💡 Limite gastos variáveis a **${_fmtBrl(dailySuggested)}/dia** para bater a meta.';
    }

    // 10. Reserva de Emergência
    if (lower.contains('reserva') || lower.contains('emerg')) {
      return '🛡️ **Reserva atual:** **${_fmtBrl(metrics.currentBalance)}**, cobrindo **${metrics.formattedEmergencyMonths}** dos seus custos (meta ideal: **6 meses**).';
    }

    // 11. Resumo curto padrão
    return '📊 **Saldo:** **${_fmtBrl(metrics.currentBalance)}** | **Gastos no mês:** **${_fmtBrl(metrics.totalExpense)}** (${effectiveIncome > 0 ? "limite seguro: **${_fmtBrl(dailySuggested)}/dia**" : "Score **${metrics.roundedScore}/100**"}).';
  }
}

final fiboChatControllerProvider =
    NotifierProvider<FiboChatNotifier, FiboChatState>(FiboChatNotifier.new);

