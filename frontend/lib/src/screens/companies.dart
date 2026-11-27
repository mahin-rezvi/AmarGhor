import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class CompaniesScreen extends ConsumerStatefulWidget {
  const CompaniesScreen({super.key});

  @override
  ConsumerState<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends ConsumerState<CompaniesScreen> {
  final _query = TextEditingController();
  int _page = 1;
  late Future<CompanyDirectoryPage> _request;

  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).companies();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    _loadPage(1);
  }

  void _loadPage(int page) {
    setState(() {
      _page = page;
      _request =
          ref.read(apiProvider).companies(q: _query.text.trim(), page: page);
    });
  }

  Future<void> _refresh() async {
    final request =
        ref.read(apiProvider).companies(q: _query.text.trim(), page: _page);
    setState(() => _request = request);
    await request;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(uiText(context, 'Companies'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            actions: const [BrandActions()]),
        body: ConstrainedPage(
            maxWidth: 1000,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(uiText(context, 'Find a real estate company'),
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(color: brandInk, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(uiText(context, 'Explore local agencies and their homes.'),
                  style: const TextStyle(color: brandMuted)),
              const SizedBox(height: 18),
              TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                      hintText:
                          uiText(context, 'Search by company, city or area'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                          tooltip: tr(context).explore,
                          onPressed: _search,
                          icon: const Icon(Icons.arrow_forward_rounded)))),
              const SizedBox(height: 16),
              Expanded(
                  child: FutureBuilder<CompanyDirectoryPage>(
                      future: _request,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return InlineNotice(
                              apiMessage(snapshot.error!,
                                  'Companies could not be loaded.'),
                              icon: Icons.wifi_off_rounded,
                              onRetry: _refresh);
                        }
                        if (!snapshot.hasData) return const LoadingPane();
                        final companies = snapshot.data!;
                        if (companies.items.isEmpty) {
                          return InlineNotice(
                              uiText(
                                  context, 'No companies match your search.'),
                              icon: Icons.apartment_outlined);
                        }
                        return Column(children: [
                          Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                      '${companies.total} ${uiText(context, 'companies')}',
                                      style: const TextStyle(
                                          color: brandMuted,
                                          fontWeight: FontWeight.w600)))),
                          Expanded(
                              child: RefreshIndicator(
                                  onRefresh: _refresh,
                                  child: ListView.separated(
                                      itemCount: companies.items.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 12),
                                      itemBuilder: (context, index) =>
                                          _CompanyCard(
                                              company:
                                                  companies.items[index])))),
                          if (companies.total > companies.pageSize)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextButton.icon(
                                          onPressed: companies.page > 1
                                              ? () =>
                                                  _loadPage(companies.page - 1)
                                              : null,
                                          icon: const Icon(
                                              Icons.chevron_left_rounded),
                                          label: Text(
                                              uiText(context, 'Previous'))),
                                      Text(
                                          '${companies.page} / ${(companies.total / companies.pageSize).ceil()}',
                                          style: const TextStyle(
                                              color: brandMuted)),
                                      TextButton.icon(
                                          onPressed: companies.page *
                                                      companies.pageSize <
                                                  companies.total
                                              ? () =>
                                                  _loadPage(companies.page + 1)
                                              : null,
                                          icon: const Icon(
                                              Icons.chevron_right_rounded),
                                          label: Text(uiText(context, 'Next'))),
                                    ])),
                        ]);
                      })),
            ])),
      );
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.company});
  final PublicCompany company;

  @override
  Widget build(BuildContext context) => Card(
      child: InkWell(
          onTap: () => context.push('/companies/${company.userId}'),
          child: Padding(
              padding: const EdgeInsets.all(14),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: SizedBox(
                        width: 82,
                        height: 82,
                        child: PropertyImage(url: company.logoUrl))),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(company.businessName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: brandInk,
                              fontSize: 17,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 15, color: brandMuted),
                        const SizedBox(width: 3),
                        Expanded(
                            child: Text(company.city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: brandMuted, fontSize: 12))),
                      ]),
                      if (company.description.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(company.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: brandMuted, height: 1.35)),
                      ],
                      if (company.serviceAreas.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: company.serviceAreas
                                .take(3)
                                .map((area) => Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(area,
                                        style: const TextStyle(fontSize: 11))))
                                .toList()),
                      ],
                    ])),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const Icon(Icons.arrow_forward_rounded,
                      color: brandGreen, size: 19),
                  const SizedBox(height: 8),
                  Text('${company.activeListingCount}',
                      style: const TextStyle(
                          color: brandGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 17)),
                  Text(uiText(context, 'homes'),
                      style: const TextStyle(color: brandMuted, fontSize: 11)),
                ]),
              ]))));
}

class CompanyDetailScreen extends ConsumerStatefulWidget {
  const CompanyDetailScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CompanyDetailScreen> createState() =>
      _CompanyDetailScreenState();
}

class _CompanyDetailScreenState extends ConsumerState<CompanyDetailScreen> {
  late Future<PublicCompany> _company;
  late Future<PropertyPage> _listings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final api = ref.read(apiProvider);
    _company = api.publicCompany(widget.id);
    _listings = api.search(filters: {
      'owner_id': widget.id,
      'page': 1,
      'page_size': 12,
      'sort': 'newest',
    });
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([_company, _listings]);
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(uiText(context, 'Could not open this contact link.'))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(uiText(context, 'Company details'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            actions: const [BrandActions()]),
        body: FutureBuilder<PublicCompany>(
            future: _company,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: InlineNotice(
                            apiMessage(
                                snapshot.error!,
                                uiText(context,
                                    'Company details could not be loaded.')),
                            icon: Icons.apartment_outlined,
                            onRetry: () => setState(_load))));
              }
              if (!snapshot.hasData) return const LoadingPane();
              final company = snapshot.data!;
              return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                    ConstrainedPage(
                        maxWidth: 1000,
                        padding: EdgeInsets.zero,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Card(
                                  child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child:
                                          LayoutBuilder(builder: (context, _) {
                                        final identity = Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  child: SizedBox(
                                                      width: 88,
                                                      height: 88,
                                                      child: PropertyImage(
                                                          url: company
                                                              .logoUrl))),
                                              const SizedBox(width: 16),
                                              Expanded(
                                                  child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                    Text(company.businessName,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .headlineSmall
                                                            ?.copyWith(
                                                                color: brandInk,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800)),
                                                    const SizedBox(height: 5),
                                                    Text(
                                                        '${company.city}${company.foundedYear == null ? '' : ' • Est. ${company.foundedYear}'}',
                                                        style: const TextStyle(
                                                            color: brandMuted)),
                                                    if (company.serviceAreas
                                                        .isNotEmpty) ...[
                                                      const SizedBox(height: 8),
                                                      Text(
                                                          '${uiText(context, 'Service areas')}: ${company.serviceAreas.join(', ')}',
                                                          style: const TextStyle(
                                                              color: brandMuted,
                                                              fontSize: 12)),
                                                    ],
                                                  ])),
                                            ]);
                                        return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              identity,
                                              if (company
                                                  .description.isNotEmpty) ...[
                                                const SizedBox(height: 18),
                                                Text(company.description,
                                                    style: const TextStyle(
                                                        height: 1.5)),
                                              ],
                                              if (company.officeAddress !=
                                                      null ||
                                                  company.publicPhone != null ||
                                                  company.publicEmail != null ||
                                                  company.website != null) ...[
                                                const SizedBox(height: 18),
                                                const Divider(),
                                                Wrap(
                                                    spacing: 8,
                                                    runSpacing: 8,
                                                    children: [
                                                      if (company.publicPhone !=
                                                          null)
                                                        OutlinedButton.icon(
                                                            onPressed: () =>
                                                                _open(Uri(
                                                                    scheme:
                                                                        'tel',
                                                                    path: company
                                                                        .publicPhone)),
                                                            icon: const Icon(
                                                                Icons.call),
                                                            label: Text(company
                                                                .publicPhone!)),
                                                      if (company.publicEmail !=
                                                          null)
                                                        OutlinedButton.icon(
                                                            onPressed: () =>
                                                                _open(Uri(
                                                                    scheme:
                                                                        'mailto',
                                                                    path: company
                                                                        .publicEmail)),
                                                            icon: const Icon(Icons
                                                                .email_outlined),
                                                            label: Text(company
                                                                .publicEmail!)),
                                                      if (company.website !=
                                                          null)
                                                        OutlinedButton.icon(
                                                            onPressed: () => _open(
                                                                Uri.parse(company
                                                                    .website!)),
                                                            icon: const Icon(Icons
                                                                .open_in_new),
                                                            label: Text(uiText(
                                                                context,
                                                                'Website'))),
                                                    ]),
                                                if (company.officeAddress !=
                                                    null) ...[
                                                  const SizedBox(height: 10),
                                                  Text(company.officeAddress!,
                                                      style: const TextStyle(
                                                          color: brandMuted)),
                                                ],
                                              ],
                                            ]);
                                      }))),
                              const SizedBox(height: 24),
                              SectionHeading(
                                  title: uiText(context, 'Available homes')),
                              const SizedBox(height: 12),
                              FutureBuilder<PropertyPage>(
                                  future: _listings,
                                  builder: (context, listingSnapshot) {
                                    if (listingSnapshot.hasError) {
                                      return InlineNotice(
                                          apiMessage(listingSnapshot.error!,
                                              'Company listings could not be loaded.'),
                                          onRetry: () => setState(_load));
                                    }
                                    if (!listingSnapshot.hasData) {
                                      return const SizedBox(
                                          height: 180, child: LoadingPane());
                                    }
                                    final items = listingSnapshot.data!.items;
                                    return items.isEmpty
                                        ? InlineNotice(uiText(context,
                                            'This company has no available homes right now.'))
                                        : propertyGrid(context, items);
                                  }),
                            ])),
                  ]));
            }),
      );
}
