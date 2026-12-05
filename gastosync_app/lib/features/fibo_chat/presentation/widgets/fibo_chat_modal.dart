import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../settings/domain/models/user_profile.dart';
import '../controllers/fibo_chat_controller.dart';
import 'fibo_ai_brand.dart';

class _QuickPrompt {
  const _QuickPrompt(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// Paleta auxiliar do chat (independente do ThemeMode do sistema)
class _ChatColors {
  _ChatColors._();

  static const Color onlineGreen = Color(0xFF34D399); // Emerald 400
  static const Color headerMuted = Color(0xFF94A3B8); // Slate 400
  static const Color bubbleShadow = Color(0x0F0F172A);
}

/// Modal / BottomSheet conversacional do botão `G✨` para dúvidas e análises financeiras (FR-006)
class GastoSyncAiChatModal extends ConsumerStatefulWidget {
  const GastoSyncAiChatModal({this.isBottomSheet = false, super.key});

  /// Quando `true`, renderiza a alça de arraste do layout mobile (BottomSheet)
  final bool isBottomSheet;

  static Future<void> show(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final barrierColor = AppTheme.navyDark.withValues(alpha: 0.45);

    // Web / Tablet: diálogo centralizado
    if (size.width >= 600) {
      return showDialog<void>(
        context: context,
        barrierColor: barrierColor,
        builder: (ctx) => Theme(
          data: AppTheme.lightTheme,
          child: Dialog(
            backgroundColor: AppTheme.cardSurface,
            surfaceTintColor: Colors.transparent,
            elevation: 24,
            shadowColor: Colors.black.withValues(alpha: 0.35),
            clipBehavior: Clip.antiAlias,
            insetPadding: const EdgeInsets.all(24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: SizedBox(
              width: 460,
              height: math.min(680.0, size.height - 48),
              child: const GastoSyncAiChatModal(),
            ),
          ),
        ),
      );
    }

    // Mobile: BottomSheet ocupando ~88% da tela e respeitando o teclado
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: barrierColor,
      backgroundColor: AppTheme.cardSurface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final mq = MediaQuery.of(ctx);
        final keyboard = mq.viewInsets.bottom;
        final bottomInset = math.max(keyboard, mq.viewPadding.bottom);
        final height = math.max(
          280.0,
          math.min(
            mq.size.height * 0.88,
            mq.size.height - bottomInset - mq.viewPadding.top - 8,
          ),
        );
        return Theme(
          data: AppTheme.lightTheme,
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SizedBox(
              height: height,
              child: const GastoSyncAiChatModal(isBottomSheet: true),
            ),
          ),
        );
      },
    );
  }

  @override
  ConsumerState<GastoSyncAiChatModal> createState() =>
      _GastoSyncAiChatModalState();
}

@immutable

class _GastoSyncAiChatModalState extends ConsumerState<GastoSyncAiChatModal> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();

  static const List<_QuickPrompt> _quickPrompts = [
    _QuickPrompt(
      Icons.local_fire_department_rounded,
      'Como está meu Burn Rate este mês?',
    ),
    _QuickPrompt(
      Icons.savings_rounded,
      'Como atingir 20% de taxa de poupança?',
    ),
    _QuickPrompt(
      Icons.shield_rounded,
      'Avaliar minha reserva de emergência',
    ),
  ];

  static const List<_QuickPrompt> _simplifiedQuickPrompts = [
    _QuickPrompt(
      Icons.receipt_long_rounded,
      'Quais boletos vencem este mês?',
    ),
    _QuickPrompt(
      Icons.credit_card_rounded,
      'Como está minha fatura do cartão?',
    ),
    _QuickPrompt(
      Icons.pie_chart_outline_rounded,
      'Resumo dos meus gastos do mês',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _inputFocusNode.addListener(_onFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(fiboChatControllerProvider.notifier).checkAgentStatus();
    });
  }

  @override
  void dispose() {
    _inputFocusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendPrompt([String? presetPrompt]) async {
    final rawText = (presetPrompt ?? _inputController.text).trim();
    if (rawText.isEmpty) return;

    final chatState = ref.read(fiboChatControllerProvider);
    if (chatState.isSending) return;

    if (presetPrompt == null) {
      _inputController.clear();
    }

    _scrollToBottom();
    await ref.read(fiboChatControllerProvider.notifier).sendMessage(rawText);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(fiboChatControllerProvider);
    final messages = chatState.messages;
    final isSending = chatState.isSending;
    final hasUserMessages = chatState.hasUserMessages;

    final items = <Widget>[
      for (var i = 0; i < messages.length; i++)
        Padding(
          padding: EdgeInsets.only(
            top: i == 0
                ? 0
                : (messages[i].isUser == messages[i - 1].isUser ? 6 : 16),
          ),
          child: _MessageBubble(message: messages[i]),
        ),
      if (!hasUserMessages) ...[
        const SizedBox(height: 20),
        _SuggestionList(
          prompts: ref.watch(userProfileProvider).isSimplifiedMode
              ? _simplifiedQuickPrompts
              : _quickPrompts,
          enabled: !isSending,
          onSelected: _sendPrompt,
        ),
      ] else if (!isSending &&
          messages.isNotEmpty &&
          !messages.last.isUser) ...[
        Padding(
          padding: const EdgeInsets.only(left: 36, top: 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: ref.watch(userProfileProvider).isSimplifiedMode
                ? [
                    _FollowUpChip(
                      label: 'Boletos a vencer',
                      icon: Icons.receipt_long_rounded,
                      onTap: () => _sendPrompt('Quais boletos vão vencer?'),
                    ),
                    _FollowUpChip(
                      label: 'Resumo de gastos do mês',
                      icon: Icons.pie_chart_outline_rounded,
                      onTap: () => _sendPrompt('Resumo dos meus gastos do mês'),
                    ),
                    _FollowUpChip(
                      label: 'Analisar meus cartões',
                      icon: Icons.credit_card_rounded,
                      onTap: () =>
                          _sendPrompt('Como está o uso dos meus cartões?'),
                    ),
                  ]
                : [
                    _FollowUpChip(
                      label: 'Quero uma análise mais completa',
                      icon: Icons.auto_awesome_outlined,
                      onTap: () => _sendPrompt(
                        'Me dê uma análise mais completa e passo a passo sobre isso.',
                      ),
                    ),
                    _FollowUpChip(
                      label: 'Posso gastar R\$ 100 hoje?',
                      icon: Icons.shopping_bag_outlined,
                      onTap: () => _sendPrompt('Posso gastar R\$ 100 hoje?'),
                    ),
                    _FollowUpChip(
                      label: 'Analisar meus cartões',
                      icon: Icons.credit_card_rounded,
                      onTap: () =>
                          _sendPrompt('Como está o uso dos meus cartões?'),
                    ),
                  ],
          ),
        ),
      ],
      if (isSending) ...[
        const SizedBox(height: 16),
        const _TypingBubble(),
      ],
    ];

    return ColoredBox(
      key: const Key('gastosync_ai_chat_modal'),
      color: AppTheme.backgroundLight,
      child: Column(
        children: [
          _ChatHeader(
            showDragHandle: widget.isBottomSheet,
            isOnline: chatState.isAgentOnline,
            onClear: () {
              ref.read(fiboChatControllerProvider.notifier).clearConversation();
              _scrollToBottom();
            },
            onClose: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              children: items,
            ),
          ),
          _buildComposer(isSending),
        ],
      ),
    );
  }

  Widget _buildComposer(bool isSending) {
    final focused = _inputFocusNode.hasFocus;

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.cardSurface,
        border: Border(top: BorderSide(color: AppTheme.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        bottom: !widget.isBottomSheet,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                decoration: BoxDecoration(
                  color: focused
                      ? AppTheme.cardSurface
                      : AppTheme.backgroundLight,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: focused
                        ? AppTheme.emeraldPrimary
                        : AppTheme.cardBorder,
                    width: focused ? 1.5 : 1,
                  ),
                  boxShadow: focused
                      ? [
                          BoxShadow(
                            color:
                                AppTheme.emeraldPrimary.withValues(alpha: 0.12),
                            blurRadius: 0,
                            spreadRadius: 3,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('ai_chat_input_field'),
                        controller: _inputController,
                        focusNode: _inputFocusNode,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _sendPrompt(),
                        cursorColor: AppTheme.emeraldPrimary,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: ref.watch(userProfileProvider).isSimplifiedMode
                              ? 'Pergunte sobre seus boletos, faturas ou gastos...'
                              : 'Pergunte sobre seus gastos ou metas...',
                          hintStyle: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 14,
                          ),
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _inputController,
                      builder: (context, value, _) {
                        final canSend =
                            value.text.trim().isNotEmpty && !isSending;
                        return SizedBox(
                          width: 40,
                          height: 40,
                          child: IconButton.filled(
                            key: const Key('ai_chat_send_button'),
                            tooltip: 'Enviar',
                            onPressed: canSend ? () => _sendPrompt() : null,
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              backgroundColor: AppTheme.emeraldPrimary,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: AppTheme.cardBorder,
                              disabledForegroundColor: AppTheme.textMuted,
                            ),
                            icon: isSending
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.textMuted,
                                    ),
                                  )
                                : const Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 20,
                                  ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'A IA pode cometer erros. Confira informações importantes.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cabeçalho escuro do chat com avatar da IA, status Online/Offline e botão fechar
class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.showDragHandle,
    required this.isOnline,
    required this.onClose,
    this.onClear,
  });

  final bool showDragHandle;
  final bool isOnline;
  final VoidCallback onClose;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final statusColor =
        isOnline ? _ChatColors.onlineGreen : AppTheme.warningAmber;
    final statusLabel = isOnline ? 'Online' : 'Offline';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, showDragHandle ? 10 : 18, 12, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.navyDark, AppTheme.navySurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDragHandle) ...[
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [AppTheme.emeraldPrimary, AppTheme.emeraldDeep],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              AppTheme.emeraldPrimary.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const GastoSyncAiLogo(size: 26, monochrome: true),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.navyDark, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Assistente GastoSync IA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Flexible(
                          child: Text(
                            '  •  Análise Financeira • Llama 3.3',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _ChatColors.headerMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (onClear != null) ...[
                IconButton(
                  tooltip: 'Nova conversa',
                  onPressed: onClear,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    foregroundColor: Colors.white,
                    fixedSize: const Size(36, 36),
                    minimumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                tooltip: 'Fechar',
                onPressed: onClose,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: Colors.white,
                  fixedSize: const Size(36, 36),
                  minimumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Avatar circular pequeno da IA exibido ao lado das respostas
class _AiAvatar extends StatelessWidget {
  const _AiAvatar();

  @override
  Widget build(BuildContext context) {
    return const GastoSyncAiBadge(size: 28, circular: true);
  }
}

/// Bolha de mensagem (usuário à direita em verde ajustada ao texto, IA à esquerda em card elegante)
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  static String _formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = screenWidth >= 600
        ? 440.0
        : math.min(380.0, screenWidth * 0.82);

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.emeraldPrimary, AppTheme.emeraldDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: _ChatColors.bubbleShadow,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.8,
                  fontWeight: FontWeight.w500,
                  height: 1.42,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatTime(message.timestamp),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: _AiAvatar(),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 10),
            decoration: BoxDecoration(
              color: AppTheme.cardSurface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: AppTheme.cardBorder),
              boxShadow: const [
                BoxShadow(
                  color: _ChatColors.bubbleShadow,
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _AiStructuredMessageView(rawText: message.text),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 11,
                      color: AppTheme.emeraldPrimary.withValues(alpha: 0.85),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Fibo · ${_formatTime(message.timestamp)}',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Renderizador estruturado para respostas da IA:
/// - Quebra automaticamente listas inline (`1) ... 2) ...` ou `1. ... 2. ...`) em itens visuais separados;
/// - Aplica tipografia leve e legível no texto corrido e destaca automaticamente valores `R$` e `%`;
/// - Exibe cards numerados e marcadores esmeralda limpos no Mobile e no Web.
class _AiStructuredMessageView extends StatefulWidget {
  const _AiStructuredMessageView({required this.rawText});

  final String rawText;

  @override
  State<_AiStructuredMessageView> createState() =>
      _AiStructuredMessageViewState();
}

class _AiStructuredMessageViewState extends State<_AiStructuredMessageView> {
  bool _isExpanded = false;

  /// Normaliza textos corridos enviados pela IA (ex: "Passo a passo: 1) ... 2) ...")
  /// em linhas estruturadas para apresentação visual limpa.
  static String _normalizeStructure(String raw) {
    var text = raw.replaceAll('\r\n', '\n').trim();

    // Separa prefixos como "Passo a passo:" ou "Resumo:" em sua própria linha de título
    text = text.replaceAllMapped(
      RegExp(
        r'^(passo a passo|resumo|an[aá]lise|como funciona|detalhamento)\s*:\s*',
        caseSensitive: false,
      ),
      (m) => '### ${m[1]![0].toUpperCase()}${m[1]!.substring(1)}\n',
    );

    // Quebra itens numerados inline "1) ... 2) ..." ou "1. ... 2. ..." em linhas próprias
    text = text.replaceAllMapped(
      RegExp(r'(?:(?<=\s)|^)(\d{1,2})\)\s+'),
      (m) => '\n${m[1]}. ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<=[.;!])\s+(\d{1,2})\.\s+'),
      (m) => '\n${m[1]}. ',
    );

    // Quebra bullets inline " • " em linhas próprias
    text = text.replaceAll(RegExp(r'\s+•\s+'), '\n• ');

    // Garante espaço após "R$" quando vier colado ("R$0,00" -> "R$ 0,00")
    text = text.replaceAllMapped(
      RegExp(r'R\$(\d)'),
      (m) => 'R\$ ${m[1]}',
    );

    return text.trim();
  }

  ({String summary, String? details}) _splitSummaryAndDetails(String text) {
    final normalized = _normalizeStructure(text);

    // Divisor explícito ---DETALHES---
    final separatorRegex = RegExp(
      r'\n*\s*---+\s*DETALHES\s*---+\s*\n*',
      caseSensitive: false,
    );
    if (separatorRegex.hasMatch(normalized)) {
      final parts = normalized.split(separatorRegex);
      final summary = parts.first.trim();
      final details = parts.skip(1).join('\n\n').trim();
      return (
        summary: summary.isNotEmpty ? summary : normalized,
        details: details.isNotEmpty ? details : null,
      );
    }

    return (summary: normalized, details: null);
  }

  /// Destaca `**negrito**`, valores monetários (`R$ 1.500,00`) e percentuais (`20%`)
  /// mantendo o restante do texto em peso regular suave e confortável de ler.
  List<InlineSpan> _parseRichSpans(
    String line, {
    Color baseColor = const Color(0xFF334155),
    double fontSize = 13.6,
    FontWeight defaultWeight = FontWeight.w400,
  }) {
    final tokenRegex = RegExp(
      r'\*\*(.+?)\*\*|(R\$\s*\d+(?:[.,]\d+)*(?:/dia|/m[eê]s)?)|(\b\d+(?:[.,]\d+)?%)',
    );
    final spans = <InlineSpan>[];
    int currentIndex = 0;

    for (final match in tokenRegex.allMatches(line)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(
            text: line.substring(currentIndex, match.start),
            style: TextStyle(
              color: baseColor,
              fontSize: fontSize,
              fontWeight: defaultWeight,
              height: 1.48,
            ),
          ),
        );
      }

      if (match.group(1) != null) {
        // **Negrito explícito**
        spans.add(
          TextSpan(
            text: match.group(1),
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.48,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        // Valor monetário R$ ...
        spans.add(
          TextSpan(
            text: match.group(2),
            style: TextStyle(
              color: AppTheme.emeraldDeep,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.48,
            ),
          ),
        );
      } else if (match.group(3) != null) {
        // Percentual ...%
        spans.add(
          TextSpan(
            text: match.group(3),
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.48,
            ),
          ),
        );
      }
      currentIndex = match.end;
    }

    if (currentIndex < line.length) {
      spans.add(
        TextSpan(
          text: line.substring(currentIndex),
          style: TextStyle(
            color: baseColor,
            fontSize: fontSize,
            fontWeight: defaultWeight,
            height: 1.48,
          ),
        ),
      );
    }

    return spans;
  }

  Widget _buildFormattedSection(String content) {
    final rawLines = content.split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trim();
      if (line.isEmpty) continue;

      // 1. Cabeçalhos (### Título)
      if (line.startsWith('#')) {
        final cleanHeader = line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: widgets.isEmpty ? 0 : 8, bottom: 6),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  margin: const EdgeInsets.only(right: 7),
                  decoration: BoxDecoration(
                    color: AppTheme.emeraldPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Expanded(
                  child: Text(
                    cleanHeader.replaceAll('**', ''),
                    style: const TextStyle(
                      color: AppTheme.navyDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 2. Callout de Ação Recomendada / Alerta (💡, ⚠️)
      if (line.startsWith('💡') || line.startsWith('⚠️')) {
        final isWarning = line.startsWith('⚠️');
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 6, bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: isWarning
                  ? AppTheme.warningBadgeBg.withValues(alpha: 0.65)
                  : AppTheme.emeraldSoftBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isWarning
                    ? AppTheme.warningBorder
                    : AppTheme.emeraldBadgeBg,
              ),
            ),
            child: RichText(
              text: TextSpan(
                children: _parseRichSpans(
                  line,
                  baseColor:
                      isWarning ? AppTheme.warningDark : AppTheme.emeraldDeep,
                  fontSize: 13,
                  defaultWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      // 3. Item de lista com bullet (•, -, *)
      if (line.startsWith('•') ||
          line.startsWith('- ') ||
          line.startsWith('* ')) {
        final cleanBullet =
            line.replaceFirst(RegExp(r'^[•\-*]\s*'), '').trim();
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 7, right: 9),
                  decoration: const BoxDecoration(
                    color: AppTheme.emeraldPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: _parseRichSpans(
                        cleanBullet,
                        fontSize: 13.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 4. Item numerado (1., 2., 3.) renderizado como mini-card organizado
      final numMatch = RegExp(r'^(\d+)\.\s+(.+)$').firstMatch(line);
      if (numMatch != null) {
        final stepNum = numMatch.group(1)!;
        final stepText = numMatch.group(2)!;
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.subtleSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(right: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.emeraldSoftBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    stepNum,
                    style: const TextStyle(
                      color: AppTheme.emeraldDeep,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: _parseRichSpans(
                        stepText,
                        fontSize: 13.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 5. Parágrafo padrão (peso regular suave, destacando apenas valores e negritos)
      widgets.add(
        Padding(
          padding: EdgeInsets.only(bottom: i < rawLines.length - 1 ? 6 : 0),
          child: RichText(
            text: TextSpan(
              children: _parseRichSpans(
                line,
                fontSize: 13.8,
                defaultWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: widgets,
    );
  }

  @override
  Widget build(BuildContext context) {
    final parts = _splitSummaryAndDetails(widget.rawText);
    final hasDetails = parts.details != null && parts.details!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFormattedSection(parts.summary),
        if (hasDetails) ...[
          const SizedBox(height: 8),
          if (_isExpanded) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.subtleSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: _buildFormattedSection(parts.details!),
            ),
          ],
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: AppTheme.emeraldDeep,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isExpanded ? 'Mostrar menos' : 'Ver mais',
                    style: const TextStyle(
                      color: AppTheme.emeraldDeep,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Indicador "digitando..." exibido enquanto a IA responde
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const _AiAvatar(),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.cardSurface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final phase = (_controller.value - i * 0.18) * 2 * math.pi;
                final wave = (math.sin(phase) + 1) / 2; // 0..1
                return Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 5),
                  child: Transform.translate(
                    offset: Offset(0, -3 * wave),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: AppTheme.textMuted
                            .withValues(alpha: 0.35 + 0.65 * wave),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lista de sugestões rápidas exibida antes da primeira pergunta
class _SuggestionList extends StatelessWidget {
  const _SuggestionList({
    required this.prompts,
    required this.onSelected,
    required this.enabled,
  });

  final List<_QuickPrompt> prompts;
  final ValueChanged<String> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SUGESTÕES',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          for (final prompt in prompts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppTheme.cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppTheme.cardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled ? () => onSelected(prompt.label) : null,
                  hoverColor: AppTheme.emeraldSoftBg,
                  splashColor: AppTheme.emeraldBadgeBg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.emeraldSoftBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            prompt.icon,
                            size: 16,
                            color: AppTheme.emeraldDark,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            prompt.label,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: AppTheme.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FollowUpChip extends StatelessWidget {
  const _FollowUpChip({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: const BorderSide(color: AppTheme.emeraldBadgeBg),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: AppTheme.emeraldSoftBg,
        splashColor: AppTheme.emeraldBadgeBg,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppTheme.emeraldDeep),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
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
    );
  }
}
