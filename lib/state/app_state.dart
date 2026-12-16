import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;

import '../data/models.dart';
import '../data/store.dart';
import '../data/xtream_api.dart';

enum SessionStatus { idle, connecting, ready, failed }

class AppState extends ChangeNotifier {
  AppState(this._store);
  final Store _store;

  Locale locale = const Locale('en');
  List<Account> accounts = [];
  Account? active;
  XtreamApi? api;
  SessionStatus status = SessionStatus.idle;
  ApiException? error;
  List<MediaItem> favorites = [];
  Map<String, HistoryEntry> history = {};
  int _epoch = 0;

  UserInfo? get user => api?.userInfo;

  Future<void> init() async {
    final saved = _store.lang;
    final device = ui.PlatformDispatcher.instance.locale.languageCode;
    locale = Locale(saved.isNotEmpty ? saved : (device == 'ar' ? 'ar' : 'en'));
    accounts = _store.loadAccounts();
    final id = _store.activeId;
    for (final a in accounts) {
      if (a.id == id) active = a;
    }
    if (active != null) {
      status = SessionStatus.connecting;
      unawaited(connect());
    }
  }

  void _loadUserData(Account a) {
    favorites = _store.loadFavorites(a.id);
    history = _store.loadHistory(a.id);
  }

  /// (Re)connects the active account; used at startup and for "try again".
  Future<void> connect() async {
    final a = active;
    if (a == null) return;
    final epoch = ++_epoch;
    api?.dispose();
    final next = XtreamApi(a);
    api = next;
    status = SessionStatus.connecting;
    error = null;
    _loadUserData(a);
    notifyListeners();
    try {
      await next.authenticate();
      if (epoch != _epoch) {
        next.dispose();
        return;
      }
      status = SessionStatus.ready;
    } on ApiException catch (e) {
      if (epoch != _epoch) {
        next.dispose();
        return;
      }
      error = e;
      status = SessionStatus.failed;
    } catch (e) {
      if (epoch != _epoch) {
        next.dispose();
        return;
      }
      error = ApiException(ApiErrorType.network, '$e');
      status = SessionStatus.failed;
    }
    notifyListeners();
  }

  /// Validates credentials; throws [ApiException] when they are wrong.
  Future<void> signIn(Account a) async {
    final probe = XtreamApi(a);
    try {
      await probe.authenticate();
    } catch (_) {
      probe.dispose();
      rethrow;
    }
    _epoch++;
    api?.dispose();
    api = probe;
    active = a;
    status = SessionStatus.ready;
    error = null;
    accounts = [...accounts.where((x) => x.id != a.id), a];
    _loadUserData(a);
    await _store.saveAccounts(accounts);
    await _store.setActive(a.id);
    notifyListeners();
  }

  Future<void> switchTo(Account a) async {
    active = a;
    await _store.setActive(a.id);
    await connect();
  }

  Future<void> signOut() async {
    _epoch++;
    api?.dispose();
    api = null;
    active = null;
    status = SessionStatus.idle;
    error = null;
    favorites = [];
    history = {};
    await _store.setActive(null);
    notifyListeners();
  }

  Future<void> removeAccount(Account a) async {
    accounts = accounts.where((x) => x.id != a.id).toList();
    await _store.saveAccounts(accounts);
    if (active?.id == a.id) {
      await signOut();
    } else {
      notifyListeners();
    }
  }

  Future<void> setLocale(Locale l) async {
    locale = l;
    await _store.setLang(l.languageCode);
    notifyListeners();
  }

  // ---------- my list ----------

  bool isFavorite(MediaItem i) => favorites.any((f) => f.key == i.key);

  Future<void> toggleFavorite(MediaItem i) async {
    final a = active;
    if (a == null) return;
    favorites = isFavorite(i)
        ? favorites.where((f) => f.key != i.key).toList()
        : [i, ...favorites];
    notifyListeners();
    await _store.saveFavorites(a.id, favorites);
  }

  // ---------- continue watching ----------

  HistoryEntry? historyFor(MediaItem i) => history[i.key];

  List<HistoryEntry> get continueWatching {
    final list = history.values
        .where((h) => h.item.kind != MediaKind.live && h.positionMs > 5000 && h.progress < 0.95)
        .toList()
      ..sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
    return list.take(20).toList();
  }

  void saveProgress(
    MediaItem item, {
    String episodeId = '',
    String episodeTitle = '',
    required int positionMs,
    required int durationMs,
  }) {
    final a = active;
    if (a == null || item.kind == MediaKind.live) return;
    history[item.key] = HistoryEntry(
      item: item,
      episodeId: episodeId,
      episodeTitle: episodeTitle,
      positionMs: positionMs,
      durationMs: durationMs,
    );
    unawaited(_store.saveHistory(a.id, history));
  }

  void clearProgress(MediaItem item) {
    final a = active;
    if (a == null) return;
    if (history.remove(item.key) != null) {
      unawaited(_store.saveHistory(a.id, history));
    }
  }

  /// Lets screens refresh after playback without notifying during unmount.
  void touch() => notifyListeners();
}
