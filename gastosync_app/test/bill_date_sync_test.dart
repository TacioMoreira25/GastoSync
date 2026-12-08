import 'package:flutter_test/flutter_test.dart';
import 'package:gastosync_app/features/transactions/data/services/cloud_sync_service.dart';

void main() {
  test('parseDateOnly preserva o dia do calendário sem deslocar -1 dia em UTC-3', () {
    final fromUtcMidnight = CloudSyncService.parseDateOnly('2026-12-10T00:00:00Z');
    expect(fromUtcMidnight.year, 2026);
    expect(fromUtcMidnight.month, 12);
    expect(fromUtcMidnight.day, 10);

    final fromDateOnly = CloudSyncService.parseDateOnly('2026-12-10');
    expect(fromDateOnly.year, 2026);
    expect(fromDateOnly.month, 12);
    expect(fromDateOnly.day, 10);
  });

  test('formatDateOnlyForCloud serializa ao meio-dia UTC do mesmo dia local', () {
    final encoded = CloudSyncService.formatDateOnlyForCloud(
      DateTime(2026, 12, 10, 23, 30),
    );
    expect(encoded.startsWith('2026-12-10T12:00:00'), isTrue);
  });
}
