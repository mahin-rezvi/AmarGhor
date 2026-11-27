import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'l10n/app_localizations.dart';
import 'src/providers.dart';
import 'src/screens.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
      GoRoute(
          path: '/search',
          builder: (_, state) => SearchScreen(
              initialFilters: state.uri.queryParametersAll.map((key, value) =>
                  MapEntry(key, value.length == 1 ? value.first : value)))),
      GoRoute(
          path: '/property/:id',
          builder: (_, state) =>
              PropertyScreen(id: int.parse(state.pathParameters['id']!))),
      GoRoute(path: '/favorites', builder: (_, __) => const FavoritesScreen()),
      GoRoute(path: '/account', builder: (_, __) => const AccountScreen()),
      GoRoute(
          path: '/publish',
          builder: (_, state) => PublishScreen(
              listingId:
                  int.tryParse(state.uri.queryParameters['edit'] ?? ''))),
      GoRoute(path: '/manage', builder: (_, __) => const ManageScreen()),
      GoRoute(path: '/companies', builder: (_, __) => const CompaniesScreen()),
      GoRoute(
          path: '/companies/:id',
          builder: (_, state) =>
              CompanyDetailScreen(id: int.parse(state.pathParameters['id']!))),
      GoRoute(path: '/owner', builder: (_, __) => const OwnerWorkspaceScreen()),
      GoRoute(
          path: '/owner/profile',
          builder: (_, __) => const OwnerProfileScreen()),
      GoRoute(
          path: '/company', builder: (_, __) => const CompanyProfileScreen()),
      GoRoute(path: '/messages', builder: (_, __) => const MessagesScreen()),
      GoRoute(
          path: '/messages/:id',
          builder: (_, state) =>
              ConversationScreen(id: int.parse(state.pathParameters['id']!))),
      GoRoute(path: '/visits', builder: (_, __) => const VisitsScreen()),
      GoRoute(
          path: '/notifications',
          builder: (_, __) => const NotificationsScreen()),
      GoRoute(
          path: '/preferences', builder: (_, __) => const PreferencesScreen()),
      GoRoute(path: '/admin', builder: (_, __) => const AdminScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

void main() => runApp(const ProviderScope(child: AmarGhorApp()));

class AmarGhorApp extends ConsumerWidget {
  const AmarGhorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(sessionBootstrapProvider);
    return boot.when(
      loading: () => const MaterialApp(home: _StartingScreen()),
      error: (_, __) => _application(ref),
      data: (_) => _application(ref),
    );
  }

  Widget _application(WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    return MaterialApp.router(
      title: 'AmarGhor — আমারঘর',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff1d6a52),
            surface: const Color(0xfff7f8f5)),
        scaffoldBackgroundColor: const Color(0xfff7f8f5),
        visualDensity: VisualDensity.standard,
        appBarTheme: const AppBarTheme(
            foregroundColor: Color(0xff183a32),
            backgroundColor: Color(0xfff7f8f5),
            surfaceTintColor: Colors.transparent),
        textTheme: const TextTheme(
            headlineMedium: TextStyle(
                color: Color(0xff183a32),
                fontWeight: FontWeight.w800,
                letterSpacing: -.8),
            titleLarge: TextStyle(
                color: Color(0xff183a32),
                fontWeight: FontWeight.w700,
                letterSpacing: -.3),
            bodyLarge: TextStyle(height: 1.45),
            bodyMedium: TextStyle(height: 1.4)),
        cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xffe2e8e3))),
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias),
        inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xffdce4de))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xffdce4de))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: Color(0xff1d6a52), width: 1.5)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 15)),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontWeight: FontWeight.w700))),
        outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                side: const BorderSide(color: Color(0xffdce4de)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)))),
        textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)))),
        chipTheme: ChipThemeData(
            backgroundColor: const Color(0xffeef3ef),
            selectedColor: const Color(0xffdcebe1),
            side: BorderSide.none,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            labelStyle: const TextStyle(fontWeight: FontWeight.w600)),
        navigationBarTheme: NavigationBarThemeData(
            height: 70,
            backgroundColor: Colors.white,
            indicatorColor: const Color(0xffe3efe7),
            labelTextStyle: WidgetStateProperty.resolveWith((states) =>
                TextStyle(
                    fontSize: 12,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w700
                        : FontWeight.w500))),
        dividerTheme:
            const DividerThemeData(color: Color(0xffe2e8e3), thickness: 1),
        progressIndicatorTheme:
            const ProgressIndicatorThemeData(color: Color(0xff1d6a52)),
        snackBarTheme:
            const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

class _StartingScreen extends StatelessWidget {
  const _StartingScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          _BrandMark(size: 64),
          SizedBox(height: 20),
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text('AmarGhor • আমারঘর'),
        ])),
      );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: const Color(0xff1d6a52),
            borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(Icons.home_rounded, size: size * .58, color: Colors.white),
      );
}
