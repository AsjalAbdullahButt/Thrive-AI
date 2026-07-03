import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/medical_event.dart';

/// Local-only medical history persistence — backend integration deferred.
/// There is no backend model for medical history, so records live on-device
/// as a JSON list in the platform secure store (Keystore / Keychain), never
/// in plain SharedPreferences. Mirrors the `TokenStorage` patterns.
class MedicalHistoryStore {
  MedicalHistoryStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static final MedicalHistoryStore instance = MedicalHistoryStore();

  final FlutterSecureStorage _storage;

  static const _key = 'medical_history_v1';

  /// All stored events, newest first. Any storage/decode failure (keystore
  /// unavailable, no plugin in tests, corrupt entry) reads as an empty list.
  Future<List<MedicalEvent>> readAll() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final events = decoded
          .whereType<Map>()
          .map((e) => MedicalEvent.fromJson(e.cast<String, dynamic>()))
          .toList();
      events.sort((a, b) => b.dateTime.compareTo(a.dateTime));
      return events;
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeAll(List<MedicalEvent> events) async {
    await _storage.write(
      key: _key,
      value: jsonEncode([for (final e in events) e.toJson()]),
    );
  }

  Future<void> add(MedicalEvent event) async {
    final events = await readAll();
    await writeAll([event, ...events]);
  }

  /// Apply the timeline's category/date filters to already-loaded events.
  static List<MedicalEvent> filtered(
    List<MedicalEvent> all, {
    MedicalCategory? category,
    required MedicalRange range,
    required DateTime now,
  }) {
    return [
      for (final event in all)
        if ((category == null || event.category == category) &&
            event.inRange(range, now))
          event,
    ];
  }
}
