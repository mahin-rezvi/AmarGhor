import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'controllers.dart';

final apiProvider = Provider<AmarGhorApi>((ref) => AmarGhorApi());
final authProvider = StateNotifierProvider<AuthController, Session?>(
    (ref) => AuthController(ref.watch(apiProvider)));
final favoritesProvider = StateNotifierProvider<FavoritesController, Set<int>>(
    (ref) => FavoritesController(ref.watch(apiProvider)));
final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));
final sessionBootstrapProvider =
    FutureProvider<void>((ref) => ref.read(authProvider.notifier).restore());
