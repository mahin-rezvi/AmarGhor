import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});
  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  Future<List<Property>>? _request;
  @override
  void initState() {
    super.initState();
    if (ref.read(authProvider) != null) _load();
  }

  void _load() {
    _request = ref.read(apiProvider).favorites();
    if (mounted) setState(() {});
    ref.read(favoritesProvider.notifier).load().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final session = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(
          title: Text(loc.saved,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: session == null
          ? Center(
              child: ConstrainedPage(
                  maxWidth: 480,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.favorite_border,
                        size: 52, color: brandGreen),
                    const SizedBox(height: 12),
                    Text(loc.signInToContinue),
                    const SizedBox(height: 14),
                    FilledButton(
                        onPressed: () => context.push('/account'),
                        child: Text(loc.login))
                  ])))
          : FutureBuilder<List<Property>>(
              future: _request,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: InlineNotice(
                              apiMessage(snapshot.error!,
                                  'Saved homes could not load.'),
                              onRetry: _load)));
                }
                if (!snapshot.hasData) return const LoadingPane();
                if (snapshot.data!.isEmpty) {
                  return Center(
                      child: ConstrainedPage(
                          maxWidth: 500,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.favorite_border,
                                size: 52, color: brandGreen),
                            const SizedBox(height: 12),
                            Text(
                                uiText(context,
                                    'Save homes you like and compare them here.'),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                                onPressed: () => context.push('/search'),
                                icon: const Icon(Icons.search),
                                label: Text(loc.explore))
                          ])));
                }
                return SingleChildScrollView(
                    child: ConstrainedPage(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                      const SizedBox(height: 18),
                      SectionHeading(
                          title: uiText(context, '{count} saved homes',
                              {'count': snapshot.data!.length}),
                          action: loc.explore,
                          onTap: () => context.push('/search')),
                      propertyGrid(context, snapshot.data!,
                          padding: const EdgeInsets.only(bottom: 24))
                    ])));
              },
            ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 700
          ? const MainNavigation(selectedIndex: 2)
          : null,
    );
  }
}
