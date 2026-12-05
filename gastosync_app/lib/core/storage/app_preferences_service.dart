import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Serviço centralizado de preferências locais (Web e Android),
/// garantindo uma única instância configurada de `FlutterSecureStorage`
/// e cache em memória para evitar flicker ou perda de estado no cold start.
class AppPreferencesService {
  AppPreferencesService._();

  static const String _simplifiedModeKey = 'gastosync_simplified_mode';
  static const String _creditCardOrderKey = 'gastosync_credit_card_order';

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static bool _simplifiedMode = false;
  static List<String> _creditCardOrder = const <String>[];

  static bool get cachedSimplifiedMode => _simplifiedMode;
  static List<String> get cachedCreditCardOrder => _creditCardOrder;

  /// Carrega todas as preferências locais antes do `runApp`.
  static Future<void> loadInitial() async {
    await Future.wait([
      readSimplifiedMode(),
      readCreditCardOrder(),
    ]);
  }

  static Future<bool> readSimplifiedMode() async {
    try {
      final raw = await _storage.read(key: _simplifiedModeKey);
      _simplifiedMode = raw == 'true';
    } catch (_) {}
    return _simplifiedMode;
  }

  static Future<void> writeSimplifiedMode(bool enabled) async {
    _simplifiedMode = enabled;
    try {
      await _storage.write(
        key: _simplifiedModeKey,
        value: enabled ? 'true' : 'false',
      );
    } catch (_) {}
  }

  static Future<List<String>> readCreditCardOrder() async {
    try {
      final raw = await _storage.read(key: _creditCardOrderKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _creditCardOrder = decoded.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}
    return _creditCardOrder;
  }

  static Future<void> writeCreditCardOrder(List<String> order) async {
    _creditCardOrder = List<String>.unmodifiable(order);
    try {
      await _storage.write(
        key: _creditCardOrderKey,
        value: jsonEncode(order),
      );
    } catch (_) {}
  }

  @visibleForTesting
  static void resetCacheForTest() {
    _simplifiedMode = false;
    _creditCardOrder = const <String>[];
  }
}
