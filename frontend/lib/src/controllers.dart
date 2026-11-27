import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';

class FavoritesController extends StateNotifier<Set<int>> {
  FavoritesController(this.api) : super(<int>{});
  final AmarGhorApi api;

  Future<void> load() async {
    final items = await api.favorites();
    state = items.map((item) => item.id).toSet();
  }

  Future<void> toggle(int id) async {
    final previous = state;
    final enabled = !state.contains(id);
    if (enabled) {
      state = {...state, id};
    } else {
      state = {...state}..remove(id);
    }
    try {
      await api.favorite(id, enabled);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  void clear() => state = <int>{};
}

class AuthController extends StateNotifier<Session?> {
  AuthController(this.api) : super(null);
  final AmarGhorApi api;

  Future<void> restore() async {
    state = await api.restoreSession();
  }

  Future<void> login(String identifier, String password) async {
    state = await api.login(identifier, password);
  }

  void adoptSession(Session session) {
    state = session;
  }

  Future<void> register(
      {required String name,
      required String phone,
      required String? email,
      required String password,
      required String role,
      required String language}) async {
    state = await api.register(
        name: name,
        phone: phone,
        email: email,
        password: password,
        role: role,
        language: language);
  }

  Future<void> reloadProfile() async {
    final session = state;
    if (session == null) return;
    state = Session(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: await api.me());
  }

  Future<void> updateProfile(Map<String, dynamic> values) async {
    final session = state;
    if (session == null) return;
    state = Session(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: await api.updateProfile(values));
  }

  Future<void> switchRole(String role) async {
    final session = state;
    if (session == null) return;
    state = Session(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: await api.switchRole(role));
  }

  void replaceUser(UserProfile user) {
    final session = state;
    if (session == null) return;
    state = Session(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: user);
  }

  Future<void> logout() async {
    try {
      await api.logout();
    } finally {
      state = null;
    }
  }

  Future<void> logoutAll() async {
    try {
      await api.logoutAll();
    } finally {
      state = null;
    }
  }
}
