import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/core/layout/app_breakpoints.dart';
import 'package:gastosync_app/core/storage/app_preferences_service.dart';
import 'package:gastosync_app/features/planning/domain/models/credit_card_model.dart';
import 'package:gastosync_app/features/transactions/presentation/widgets/credit_cards_invoice_tab.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  setUp(() {
    AppPreferencesService.resetCacheForTest();
  });

  test('sortCreditCardsByOrder ordena cartões conforme preferência salva', () {
    final c1 = CreditCard(
      id: 1,
      clientUuid: 'uuid-1',
      name: 'Nubank',
      limitAmount: 1500,
      closingDay: 3,
      dueDay: 10,
    );
    final c2 = CreditCard(
      id: 2,
      clientUuid: 'uuid-2',
      name: 'BB',
      limitAmount: 2000,
      closingDay: 17,
      dueDay: 28,
    );

    final sorted = sortCreditCardsByOrder([c1, c2], ['uuid-2', 'uuid-1']);
    expect(sorted.map((c) => c.clientUuid).toList(), ['uuid-2', 'uuid-1']);
  });

  testWidgets(
    'SliverReorderableList permite arrastar cartão pelo TouchDragHandle sem conflito de scroll',
    (tester) async {
      List<String>? reordered;
      final cards = [
        CreditCard(
          id: 1,
          clientUuid: 'uuid-1',
          name: 'Nubank',
          limitAmount: 1500,
          closingDay: 3,
          dueDay: 10,
          isPrimary: true,
        ),
        CreditCard(
          id: 2,
          clientUuid: 'uuid-2',
          name: 'BB',
          limitAmount: 2000,
          closingDay: 17,
          dueDay: 28,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return CustomScrollView(
                  slivers: buildCreditCardsInvoiceSlivers(
                    context: context,
                    cards: cards,
                    customCardOrder: const [],
                    onReorderCards: (newOrder) => reordered = newOrder,
                    isReordering: true,
                    transactions: const [],
                    bills: const [],
                    referenceDate: DateTime(2026, 12, 5),
                    periodLabel: 'Dezembro 2026',
                    currencyFormatter: NumberFormat.currency(
                      locale: 'pt_BR',
                      symbol: 'R\$',
                    ),
                    dateFormatter: DateFormat('dd/MM/yyyy', 'pt_BR'),
                    onShowInvoiceOverrideDialog: (
                      _, {
                      required card,
                      required monthKey,
                      required currentOverride,
                    }) async {},
                  ),
                );
              },
            ),
          ),
        ),
      );

      final firstHandle = find.byType(TouchDragHandle).first;
      await tester.timedDrag(
        firstHandle,
        const Offset(0, 140),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();

      expect(reordered, isNotNull);
      expect(reordered, ['uuid-2', 'uuid-1']);
    },
  );
}
