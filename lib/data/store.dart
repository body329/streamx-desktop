import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Thin persistence layer over SharedPreferences. Every read is defensive:
/// corrupted data yields empty defaults instead of crashing the app.
class Store {
  Store(this._p);
  final SharedPreferences _p;

  List<dynamic> _list(String key) {
    final raw = _p.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final d = jsonDecode(raw);
      return d is List ? d : const [];
    } catch (_) {
      return const [];
    }
  }

  List<Account> loadAccounts() => [
        for (final j in _list('accounts'))
          if (Account.fromJson(j) != null) Account.fromJson(j)!,
      ];

  Future<void> saveAccounts(List<Account> a) =>
      _p.setString('accounts', jsonEncode([for (final x in a) x.toJson()]));

  String? get activeId => _p.getString('active');

  Future<void> setActive(String? id) => id == null ? _p.remove('active') : _p.setString('active', id);

  String get lang => _p.getString('lang') ?? '';
  Future<void> setLang(String l) => _p.setString('lang', l);

  List<MediaItem> loadFavorites(String accountId) => [
        for (final j in _list('fav_$accountId'))
          if (MediaItem.fromJson(j) != null) MediaItem.fromJson(j)!,
      ];

  Future<void> saveFavorites(String accountId, List<MediaItem> items) =>
      _p.setString('fav_$accountId', jsonEncode([for (final x in items) x.toJson()]));

  Map<String, HistoryEntry> loadHistory(String accountId) {
    final out = <String, HistoryEntry>{};
    for (final j in _list('hist_$accountId')) {
      final h = HistoryEntry.fromJson(j);
      if (h != null) out[h.item.key] = h;
    }
    return out;
  }

  Future<void> saveHistory(String accountId, Map<String, HistoryEntry> h) {
    final list = h.values.toList()..sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
    return _p.setString('hist_$accountId', jsonEncode([for (final x in list.take(60)) x.toJson()]));
  }
}
