import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../api.dart';
import '../providers.dart';
import '../push_notifications.dart';
import 'ui.dart';

final featuredHomesProvider =
    FutureProvider<List<Property>>((ref) => ref.watch(apiProvider).featured());
final latestHomesProvider = FutureProvider<PropertyPage>((ref) => ref
    .watch(apiProvider)
    .search(filters: const {'sort': 'newest', 'page': 1, 'page_size': 6}));
final popularLocationsProvider = FutureProvider<List<Json>>(
    (ref) => ref.watch(apiProvider).popularLocations());
final suggestedHomesProvider = FutureProvider<PropertyPage>(
    (ref) => ref.watch(apiProvider).recommendations());
final viewedHomesProvider = FutureProvider<List<Property>>(
    (ref) => ref.watch(apiProvider).recentlyViewed());

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();
  bool _pushStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = ref.read(authProvider);
      if (session != null) {
        unawaited(
            ref.read(favoritesProvider.notifier).load().catchError((_) {}));
        if (!_pushStarted) {
          _pushStarted = true;
          unawaited(PushNotifications.register(ref.read(apiProvider)));
        }
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _searchFor(String query) => context.push(Uri(
          path: '/search',
          queryParameters: query.trim().isEmpty ? null : {'q': query.trim()})
      .toString());

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          title: const Brand(),
          actions: const [BrandActions()],
        ),
        SliverToBoxAdapter(
            child: ConstrainedPage(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
              const SizedBox(height: 16),
              _HeroPanel(controller: _search, onSearch: _searchFor),
              const SizedBox(height: 32),
              SectionHeading(
                  title: loc.categories,
                  action: loc.explore,
                  onTap: () => context.push('/search')),
              _CategoryRows(
                  onSelect: (query) => context.push('/search?$query')),
              const SizedBox(height: 18),
              const _CompanyDirectoryBanner(),
              const SizedBox(height: 34),
              SectionHeading(
                  title: loc.featured,
                  action: loc.explore,
                  onTap: () => context.push('/search?sort=relevant')),
              const _FeaturedRow(),
              const SizedBox(height: 34),
              SectionHeading(
                  title: loc.recent,
                  action: loc.explore,
                  onTap: () => context.push('/search')),
              const _LatestGrid(),
              if (ref.watch(authProvider) != null) ...[
                const SizedBox(height: 34),
                SectionHeading(title: loc.recommended),
                const _Recommendations(),
                const SizedBox(height: 34),
                SectionHeading(title: loc.recentlyViewed),
                const _RecentlyViewed(),
              ],
              const SizedBox(height: 34),
              const _PopularLocations(),
              const SizedBox(height: 42),
              Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                      color: const Color(0xffedf3ee),
                      borderRadius: BorderRadius.circular(24)),
                  child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      runSpacing: 20,
                      children: [
                        SizedBox(
                            width: width > 600 ? 430 : 250,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      uiText(context,
                                          'A clearer way to find a home.'),
                                      style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: brandInk)),
                                  const SizedBox(height: 8),
                                  Text(
                                      uiText(context,
                                          'Browse reviewed listings, see costs separately, and contact property owners directly.'),
                                      style: TextStyle(
                                          color: Colors.blueGrey, height: 1.5)),
                                ])),
                        FilledButton.icon(
                            onPressed: () => context.push('/account'),
                            icon: const Icon(Icons.person_add_alt_1),
                            label: Text(ref.watch(authProvider) == null
                                ? loc.register
                                : loc.profile)),
                      ])),
              const SizedBox(height: 34),
              Center(
                  child: Text('AmarGhor • আমারঘর • ${loc.tagline}',
                      style: const TextStyle(color: Colors.blueGrey))),
              const SizedBox(height: 26),
            ]))),
      ]),
      bottomNavigationBar:
          width < 700 ? const MainNavigation(selectedIndex: 0) : null,
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.controller, required this.onSearch});
  final TextEditingController controller;
  final ValueChanged<String> onSearch;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 680;
      final search = compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _searchField(context),
              const SizedBox(height: 10),
              _searchButton(context),
            ])
          : Row(children: [
              Expanded(child: _searchField(context)),
              const SizedBox(width: 10),
              _searchButton(context),
            ]);
      final introduction =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .82),
                borderRadius: BorderRadius.circular(30)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.location_on_outlined,
                  size: 15, color: brandGreen),
              const SizedBox(width: 5),
              Text(uiText(context, 'Made for renting in Bangladesh'),
                  style: const TextStyle(
                      color: brandGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w700))
            ])),
        const SizedBox(height: 18),
        Text(uiText(context, 'Find a home that fits your life.'),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: brandInk,
                height: 1.08,
                letterSpacing: -1)),
        const SizedBox(height: 10),
        Text(
            uiText(context,
                'Clear details. Separate costs. A simpler way to rent in Bangladesh.'),
            style:
                const TextStyle(color: brandMuted, fontSize: 15, height: 1.55)),
        const SizedBox(height: 22),
        search,
      ]);

      return Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 20 : 32),
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xffe8f1eb), Color(0xfff3f5ef)]),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xffe0e9e1))),
          child: compact
              ? Column(children: [
                  introduction,
                  const SizedBox(height: 4),
                  SizedBox(
                      height: 190,
                      child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                              width: 250,
                              height: 250,
                              child: _HeroIllustration()))),
                ])
              : Row(children: [
                  Expanded(flex: 7, child: introduction),
                  const SizedBox(width: 30),
                  const Expanded(flex: 4, child: _HeroIllustration()),
                ]));
    });
  }

  Widget _searchField(BuildContext context) => TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: onSearch,
      decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          hintText: AppLocalizations.of(context)!.searchHint,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: brandGreen, width: 1.5))));

  Widget _searchButton(BuildContext context) => FilledButton.icon(
      onPressed: () => onSearch(controller.text),
      icon: const Icon(Icons.arrow_forward_rounded),
      label: Text(AppLocalizations.of(context)!.explore),
      style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17)));
}

class _HeroIllustration extends StatefulWidget {
  const _HeroIllustration();

  @override
  State<_HeroIllustration> createState() => _HeroIllustrationState();
}

class _HeroIllustrationState extends State<_HeroIllustration> {
  Offset _pointerOffset = Offset.zero;

  @override
  Widget build(BuildContext context) => SizedBox(
      height: 250,
      child: LayoutBuilder(builder: (context, constraints) {
        return MouseRegion(
            onHover: (event) => setState(() {
                  final size = constraints.biggest;
                  _pointerOffset = Offset(
                    ((event.localPosition.dx / size.width) - .5) * 8,
                    ((event.localPosition.dy / size.height) - .5) * 8,
                  );
                }),
            onExit: (_) => setState(() => _pointerOffset = Offset.zero),
            child: Stack(alignment: Alignment.center, children: [
              Container(
                  width: 226,
                  height: 218,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xffe4efe7), Color(0xffcbded1)]),
                      borderRadius: BorderRadius.circular(66))),
              AnimatedSlide(
                  offset: _pointerOffset / 180,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: const CustomPaint(
                      size: Size(250, 230), painter: _IsometricHomePainter())),
              Positioned(
                  top: 22,
                  right: 4,
                  child: _HeroFloatCard(
                      child: const Icon(Icons.key_rounded,
                          color: Color(0xffb98337), size: 22))),
              Positioned(
                  bottom: 15,
                  left: 0,
                  child: _HeroFloatCard(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.verified_rounded,
                        size: 17, color: brandGreen),
                    const SizedBox(width: 7),
                    Text(uiText(context, 'Reviewed homes'),
                        style: const TextStyle(
                            color: brandInk, fontWeight: FontWeight.w700))
                  ]))),
              Positioned(
                  top: 20,
                  left: 4,
                  child: _HeroFloatCard(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.location_on_rounded,
                        size: 16, color: brandGreen),
                    const SizedBox(width: 5),
                    Text(uiText(context, 'Dhaka'),
                        style: const TextStyle(
                            color: brandInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w700))
                  ]))),
            ]));
      }));
}

class _HeroFloatCard extends StatelessWidget {
  const _HeroFloatCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xffe4ebe5)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x1b183a32), blurRadius: 20, offset: Offset(0, 9))
          ]),
      child: child);
}

class _IsometricHomePainter extends CustomPainter {
  const _IsometricHomePainter();

  Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

  @override
  void paint(Canvas canvas, Size size) {
    const front = Offset(130, 188);
    const left = Offset(58, 146);
    const right = Offset(202, 146);
    const back = Offset(130, 104);
    const frontTop = Offset(130, 120);
    const leftTop = Offset(58, 78);
    const rightTop = Offset(202, 78);
    const backTop = Offset(130, 36);

    final shadow = Paint()..color = const Color(0x22183a32);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(130, 205), width: 178, height: 26),
        shadow);

    final platformFront = const Offset(130, 201);
    final platformLeft = const Offset(58, 159);
    final platformRight = const Offset(202, 159);
    canvas.drawPath(_poly([front, left, platformLeft, platformFront]),
        Paint()..color = const Color(0xffb7cfc0));
    canvas.drawPath(_poly([front, right, platformRight, platformFront]),
        Paint()..color = const Color(0xff95b5a2));
    canvas.drawPath(_poly([front, left, back, right]),
        Paint()..color = const Color(0xffe9f1eb));

    canvas.drawPath(_poly([leftTop, frontTop, front, left]),
        Paint()..color = const Color(0xffd7e8dc));
    canvas.drawPath(_poly([frontTop, rightTop, right, front]),
        Paint()..color = const Color(0xffabcbb7));
    canvas.drawPath(_poly([backTop, rightTop, frontTop, leftTop]),
        Paint()..color = const Color(0xfff8fbf8));
    canvas.drawPath(
        _poly([backTop, rightTop, frontTop, leftTop]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xffc4d9ca));

    final windowPaint = Paint()..color = const Color(0xfffbfdfb);
    canvas.drawPath(
        _poly([
          const Offset(73, 101),
          const Offset(91, 112),
          const Offset(91, 132),
          const Offset(73, 121)
        ]),
        windowPaint);
    canvas.drawPath(
        _poly([
          const Offset(102, 118),
          const Offset(119, 128),
          const Offset(119, 148),
          const Offset(102, 138)
        ]),
        windowPaint);
    canvas.drawPath(
        _poly([
          const Offset(145, 128),
          const Offset(165, 116),
          const Offset(165, 137),
          const Offset(145, 149)
        ]),
        windowPaint);

    final door = _poly([
      const Offset(130, 158),
      const Offset(151, 146),
      const Offset(151, 178),
      const Offset(130, 190)
    ]);
    canvas.drawPath(door, Paint()..color = const Color(0xff547c65));
    canvas.drawCircle(
        const Offset(146, 164), 1.8, Paint()..color = const Color(0xfff4d38c));

    final roofLine = Paint()
      ..color = const Color(0xff1d6a52)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(130, 37), const Offset(130, 119), roofLine);
    canvas.drawLine(
        const Offset(58, 78),
        const Offset(130, 120),
        Paint()
          ..color = const Color(0xffdce9df)
          ..strokeWidth = 1.3);
  }

  @override
  bool shouldRepaint(covariant _IsometricHomePainter oldDelegate) => false;
}

class _CategoryRows extends StatelessWidget {
  const _CategoryRows({required this.onSelect});
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) {
    final items = [
      ('Family', Icons.family_restroom_outlined, 'category=Family'),
      ('Bachelor', Icons.person_outline, 'category=Bachelor'),
      ('Sublet', Icons.meeting_room_outlined, 'category=Sublet'),
      ('Apartment', Icons.apartment_outlined, 'property_type=Apartment'),
      (
        'Independent house',
        Icons.home_work_outlined,
        'property_type=Independent%20House'
      ),
      (
        'Room / Shared room',
        Icons.bedroom_parent_outlined,
        'category=Shared%20Room'
      ),
    ];
    return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: items
            .map((item) => ActionChip(
                  avatar: Icon(item.$2, size: 18, color: brandGreen),
                  label: Text(item.$1),
                  onPressed: () => onSelect(item.$3),
                ))
            .toList());
  }
}

class _CompanyDirectoryBanner extends StatelessWidget {
  const _CompanyDirectoryBanner();

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xffe6f0e9), Color(0xfff0f4ee)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xffdce8df))),
      child: LayoutBuilder(builder: (context, constraints) {
        return Row(children: [
          Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x17183a32),
                        blurRadius: 12,
                        offset: Offset(0, 5))
                  ]),
              child: const Icon(Icons.apartment_rounded, color: brandGreen)),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(uiText(context, 'Find a real estate company'),
                    style: const TextStyle(
                        color: brandInk, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(uiText(context, 'Explore local agencies and their homes.'),
                    style: const TextStyle(
                        color: brandMuted, fontSize: 12, height: 1.35)),
              ])),
          if (constraints.maxWidth > 520)
            FilledButton.tonalIcon(
                onPressed: () => context.push('/companies'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(uiText(context, 'Browse companies')))
          else
            IconButton.filledTonal(
                tooltip: uiText(context, 'Browse companies'),
                onPressed: () => context.push('/companies'),
                icon: const Icon(Icons.arrow_forward_rounded)),
        ]);
      }));
}

class _FeaturedRow extends ConsumerWidget {
  const _FeaturedRow();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(featuredHomesProvider).when(
          data: (items) {
            if (items.isEmpty) {
              return const InlineNotice(
                  'Featured homes will appear here after an administrator highlights approved listings.');
            }
            return SizedBox(
              height: 360,
              child: LayoutBuilder(
                  builder: (context, box) => ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 16),
                        itemBuilder: (context, i) => SizedBox(
                            width:
                                box.maxWidth < 560 ? box.maxWidth * .82 : 350,
                            child: PropertyCard(property: items[i])),
                      )),
            );
          },
          error: (_, __) => const InlineNotice(
              'Featured homes could not load. Check your connection.'),
          loading: () => const SizedBox(height: 200, child: LoadingPane()),
        );
  }
}

class _LatestGrid extends ConsumerWidget {
  const _LatestGrid();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(latestHomesProvider).when(
            data: (page) => page.items.isEmpty
                ? InlineNotice(AppLocalizations.of(context)!.noListings)
                : propertyGrid(context, page.items),
            error: (_, __) => const InlineNotice(
                'We could not load homes. Check the API connection and retry.',
                icon: Icons.wifi_off_rounded),
            loading: () => const LoadingPane(),
          );
}

class _Recommendations extends ConsumerWidget {
  const _Recommendations();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(suggestedHomesProvider).when(
            data: (page) => page.items.isEmpty
                ? const InlineNotice(
                    'Save your preferred area, rent range and home type to get recommendations here.')
                : propertyGrid(context, page.items),
            error: (_, __) => const InlineNotice(
                'Save search preferences in your profile to get recommendations.'),
            loading: () => const LoadingPane(),
          );
}

class _RecentlyViewed extends ConsumerWidget {
  const _RecentlyViewed();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(viewedHomesProvider).when(
            data: (items) => items.isEmpty
                ? const InlineNotice(
                    'Homes you open will appear here when you are signed in.')
                : propertyGrid(context, items.take(6).toList()),
            error: (_, __) =>
                const InlineNotice('Recently viewed homes are unavailable.'),
            loading: () => const LoadingPane(),
          );
}

class _PopularLocations extends ConsumerWidget {
  const _PopularLocations();
  static const examples = [
    'Mirpur',
    'Mohammadpur',
    'Dhanmondi',
    'Uttara',
    'Badda',
    'Rampura',
    'Bashundhara',
    'Banani',
    'Khilgaon',
    'Adabor'
  ];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(popularLocationsProvider);
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: const Color(0xffedf3ee),
            borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeading(title: AppLocalizations.of(context)!.popular),
          result.when(
            data: (items) {
              final locations = items.isEmpty
                  ? examples
                      .map((area) => {'area': area, 'city': 'Dhaka'})
                      .toList()
                  : items;
              return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: locations.map((item) {
                    final area = item['area']?.toString() ?? '';
                    final city = item['city']?.toString() ?? '';
                    return ActionChip(
                        avatar: const Icon(Icons.location_on_outlined,
                            size: 17, color: brandGreen),
                        label: Text(area),
                        onPressed: () => context.push(Uri(
                            path: '/search',
                            queryParameters: {'q': '$area $city'}).toString()));
                  }).toList());
            },
            error: (_, __) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: examples
                    .map((area) => ActionChip(
                        label: Text(area),
                        onPressed: () => context
                            .push('/search?q=${Uri.encodeComponent(area)}')))
                    .toList()),
            loading: () => const LinearProgressIndicator(),
          ),
        ]));
  }
}
