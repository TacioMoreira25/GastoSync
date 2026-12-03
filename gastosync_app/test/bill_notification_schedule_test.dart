import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/core/services/bill_notification_service.dart';
import 'package:gastosync_app/features/transactions/domain/models/bill.dart';

void main() {
  group('BillNotificationService.buildScheduledBillReminders', () {
    test(
      'Boleto futuro com vencimento em 10 dias agenda alertas a partir de 3 dias antes nos 2 turnos',
      () {
        final now = DateTime(2026, 12, 3, 8, 0);
        final dueDate = DateTime(2026, 12, 13); // 10 dias depois
        final bills = [
          Bill(
            clientUuid: 'bill-future-10d',
            description: 'Energia Elétrica',
            amount: 250.0,
            dueDate: dueDate,
            category: 'Moradia',
          ),
        ];

        final reminders = BillNotificationService.buildScheduledBillReminders(
          bills: bills,
          reminderTime1: '09:00',
          reminderTime2: '18:00',
          now: now,
          horizonDays: 20,
          maxScheduledSlots: 10,
        );

        expect(reminders, isNotEmpty);
        // Primeiro alerta entra exatamente em dueDate - 3 dias (10/12/2026) às 09:00
        expect(reminders.first.scheduledAt, equals(DateTime(2026, 12, 10, 9, 0)));
        expect(reminders.first.title, contains('Próximo vencimento'));
        expect(reminders[1].scheduledAt, equals(DateTime(2026, 12, 10, 18, 0)));

        // Confirma presença do alerta no dia do vencimento (13/12) e dia seguinte em atraso (14/12)
        final onDueDay = reminders
            .where((r) => r.scheduledAt == DateTime(2026, 12, 13, 9, 0))
            .toList();
        expect(onDueDay.length, equals(1));
        expect(onDueDay.first.title, contains('Vence hoje'));

        final overdueDay = reminders
            .where((r) => r.scheduledAt == DateTime(2026, 12, 14, 9, 0))
            .toList();
        expect(overdueDay.length, equals(1));
        expect(overdueDay.first.title, contains('Boleto em atraso'));
      },
    );

    test('Boletos pagos ou excluídos não geram agendamentos nativos', () {
      final now = DateTime(2026, 12, 3, 8, 0);
      final bills = [
        Bill(
          clientUuid: 'bill-paid',
          description: 'Água',
          amount: 90.0,
          dueDate: DateTime(2026, 12, 4),
          category: 'Moradia',
          status: BillStatus.paid,
        ),
        Bill(
          clientUuid: 'bill-deleted',
          description: 'Internet',
          amount: 120.0,
          dueDate: DateTime(2026, 12, 4),
          category: 'Moradia',
          deletedAt: DateTime(2026, 12, 2),
        ),
      ];

      final reminders = BillNotificationService.buildScheduledBillReminders(
        bills: bills,
        reminderTime1: '09:00',
        reminderTime2: '18:00',
        now: now,
      );

      expect(reminders, isEmpty);
    });

    test('Pula turno já passado no dia atual e agenda apenas o restante', () {
      final now = DateTime(2026, 12, 3, 14, 30); // Já passou das 09:00
      final bills = [
        Bill(
          clientUuid: 'bill-today',
          description: 'Aluguel',
          amount: 1500.0,
          dueDate: DateTime(2026, 12, 3),
          category: 'Moradia',
        ),
      ];

      final reminders = BillNotificationService.buildScheduledBillReminders(
        bills: bills,
        reminderTime1: '09:00',
        reminderTime2: '18:00',
        now: now,
        horizonDays: 2,
      );

      expect(reminders.first.scheduledAt, equals(DateTime(2026, 12, 3, 18, 0)));
      expect(reminders[1].scheduledAt, equals(DateTime(2026, 12, 4, 9, 0)));
    });

    test('Horários idênticos geram apenas 1 slot por dia', () {
      final now = DateTime(2026, 12, 3, 8, 0);
      final bills = [
        Bill(
          clientUuid: 'bill-today',
          description: 'Aluguel',
          amount: 1500.0,
          dueDate: DateTime(2026, 12, 3),
          category: 'Moradia',
        ),
      ];

      final reminders = BillNotificationService.buildScheduledBillReminders(
        bills: bills,
        reminderTime1: '09:00',
        reminderTime2: '09:00',
        now: now,
        horizonDays: 1,
      );

      expect(
        reminders.map((r) => r.scheduledAt).toList(),
        equals([
          DateTime(2026, 12, 3, 9, 0),
          DateTime(2026, 12, 4, 9, 0),
        ]),
      );
    });

    test('Respeita teto maxScheduledSlots=32 para não exceder limite do Android', () {
      final now = DateTime(2026, 12, 3, 8, 0);
      final bills = [
        Bill(
          clientUuid: 'bill-overdue',
          description: 'Condomínio',
          amount: 600.0,
          dueDate: DateTime(2026, 12, 1),
          category: 'Moradia',
        ),
      ];

      final reminders = BillNotificationService.buildScheduledBillReminders(
        bills: bills,
        reminderTime1: '09:00',
        reminderTime2: '18:00',
        now: now,
        horizonDays: 60,
        maxScheduledSlots: 32,
      );

      expect(reminders.length, equals(32));
      expect(reminders.first.id, equals(1100));
      expect(reminders.last.id, equals(1131));
    });
  });
}
