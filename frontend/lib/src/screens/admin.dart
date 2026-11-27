import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

typedef _AdminData = ({
  Json stats,
  List<Json> users,
  List<Property> pending,
  PropertyPage listings,
  List<Json> reports
});

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});
  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  late Future<_AdminData> _request;
  int _tab = 0, _listingPage = 1;
  @override
  void initState() {
    super.initState();
    _request = _load();
  }

  Future<_AdminData> _load() async {
    final api = ref.read(apiProvider);
    final stats = await api.adminStats();
    final users = await api.adminUsers();
    final pending = await api.pendingListings();
    final listingPages = await Future.wait(List.generate(
        _listingPage, (index) => api.adminListings(page: index + 1)));
    final lastPage = listingPages.last;
    final listings = PropertyPage(
        items: listingPages.expand((page) => page.items).toList(),
        total: lastPage.total,
        page: lastPage.page,
        pageSize: lastPage.pageSize);
    final reports = await api.adminReports();
    return (
      stats: stats,
      users: users,
      pending: pending,
      listings: listings,
      reports: reports
    );
  }

  Future<void> _refresh() async {
    final request = _load();
    setState(() => _request = request);
    try {
      await request;
    } catch (_) {}
  }

  Future<void> _moderate(Property property, String status) async {
    String? note;
    if (status == 'rejected') {
      final controller = TextEditingController();
      note = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text(uiText(context, 'Reason for rejection')),
                  content: TextField(
                      controller: controller,
                      maxLines: 3,
                      decoration: InputDecoration(
                          labelText:
                              uiText(context, 'Explain what needs to change'))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(uiText(context, 'Cancel'))),
                    FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, controller.text.trim()),
                        child: Text(uiText(context, 'Reject')))
                  ]));
      controller.dispose();
      if (note == null) return;
    }
    try {
      await ref.read(apiProvider).moderateListing(property.id, status, note);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _reviewReport(Json report, String status) async {
    try {
      await ref
          .read(apiProvider)
          .reviewReport(report['id'] as int, status, null);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _setActive(Json json, bool active) async {
    try {
      await ref.read(apiProvider).setUserActive(json['id'] as int, active);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _verify(Json json) async {
    try {
      await ref.read(apiProvider).verifyIdentity(json['id'] as int);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _feature(Property property, bool featured) async {
    try {
      await ref.read(apiProvider).setFeatured(property.id, featured);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    if (session == null || session.role != 'admin') {
      return Scaffold(
          appBar: AppBar(title: Text(uiText(context, 'Admin dashboard'))),
          body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.admin_panel_settings_outlined,
                size: 48, color: brandGreen),
            const SizedBox(height: 12),
            Text(uiText(context, 'Administrator access is required.')),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => context.push('/account'),
                child: Text(uiText(context, 'Open account')))
          ])));
    }
    return Scaffold(
      appBar: AppBar(
          title: Text(uiText(context, 'Admin dashboard'),
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
            const BrandActions()
          ]),
      body: FutureBuilder<_AdminData>(
          future: _request,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: InlineNotice(
                          apiMessage(
                              snapshot.error!, 'Admin data could not load.'),
                          onRetry: _refresh)));
            }
            if (!snapshot.hasData) return const LoadingPane();
            final data = snapshot.data!;
            return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  ConstrainedPage(
                      padding: EdgeInsets.zero,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(spacing: 10, runSpacing: 10, children: [
                              _MetricCard(
                                  uiText(context, 'Users'),
                                  data.stats['users'] ?? 0,
                                  Icons.people_outline),
                              _MetricCard(
                                  uiText(context, 'Active listings'),
                                  data.stats['active_listings'] ?? 0,
                                  Icons.home_work_outlined),
                              _MetricCard(
                                  uiText(context, 'Pending review'),
                                  data.stats['pending_listings'] ?? 0,
                                  Icons.pending_actions_outlined),
                              _MetricCard(
                                  uiText(context, 'Property views'),
                                  data.stats['total_views'] ?? 0,
                                  Icons.visibility_outlined),
                            ]),
                            const SizedBox(height: 22),
                            SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SegmentedButton<int>(
                                    segments: [
                                      ButtonSegment(
                                          value: 0,
                                          label:
                                              Text(uiText(context, 'Pending')),
                                          icon: Icon(
                                              Icons.pending_actions_outlined)),
                                      ButtonSegment(
                                          value: 1,
                                          label: Text(
                                              uiText(context, 'All listings')),
                                          icon: Icon(Icons.home_work_outlined)),
                                      ButtonSegment(
                                          value: 2,
                                          label:
                                              Text(uiText(context, 'Reports')),
                                          icon: Icon(Icons.flag_outlined)),
                                      ButtonSegment(
                                          value: 3,
                                          label: Text(uiText(context, 'Users')),
                                          icon: Icon(Icons.people_outline)),
                                    ],
                                    selected: {
                                      _tab
                                    },
                                    onSelectionChanged: (selection) => setState(
                                        () => _tab = selection.first))),
                            const SizedBox(height: 18),
                            if (_tab == 0) ...[
                              SectionHeading(
                                  title: uiText(
                                      context, 'Listings awaiting review')),
                              if (data.pending.isEmpty)
                                const InlineNotice(
                                    'There are no listings waiting for moderation.'),
                              ...data.pending.map((property) => _PendingCard(
                                  property: property,
                                  onApprove: () =>
                                      _moderate(property, 'approved'),
                                  onReject: () =>
                                      _moderate(property, 'rejected'))),
                            ] else if (_tab == 1) ...[
                              SectionHeading(
                                  title: uiText(
                                      context,
                                      'All listings • {count}',
                                      {'count': data.listings.total})),
                              if (data.listings.items.isEmpty)
                                const InlineNotice(
                                    'No listings have been submitted.'),
                              ...data.listings.items.map((property) =>
                                  _AdminListingCard(
                                      property: property,
                                      onFeature: () => _feature(
                                          property, !property.featured),
                                      onApprove: () =>
                                          _moderate(property, 'approved'),
                                      onReject: () =>
                                          _moderate(property, 'rejected'))),
                              if (data.listings.total >
                                  _listingPage * data.listings.pageSize)
                                Align(
                                    alignment: Alignment.center,
                                    child: OutlinedButton(
                                        onPressed: () => setState(() {
                                              _listingPage++;
                                              _request = _load();
                                            }),
                                        child: Text(uiText(
                                            context, 'Load more listings')))),
                            ] else if (_tab == 2) ...[
                              SectionHeading(
                                  title: uiText(context, 'Reported listings')),
                              if (data.reports.isEmpty)
                                const InlineNotice(
                                    'There are no reports waiting for review.'),
                              ...data.reports.map((report) => _ReportCard(
                                  report: report,
                                  onDismiss: () =>
                                      _reviewReport(report, 'dismissed'),
                                  onAction: () =>
                                      _reviewReport(report, 'action_taken'))),
                            ] else ...[
                              SectionHeading(
                                  title: uiText(context, 'Accounts')),
                              ...data.users.map((json) {
                                final user = UserProfile.fromJson(json);
                                return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                          child: Text(user.name.isEmpty
                                              ? '?'
                                              : user.name[0].toUpperCase())),
                                      title: Text(user.name),
                                      subtitle: Text(
                                          '${user.phone} • ${user.role}${user.identityVerified ? ' • Identity verified' : ''}'),
                                      isThreeLine: false,
                                      trailing: PopupMenuButton<String>(
                                          onSelected: (value) {
                                            if (value == 'verify') {
                                              _verify(json);
                                            }
                                            if (value == 'disable') {
                                              _setActive(json, false);
                                            }
                                            if (value == 'enable') {
                                              _setActive(json, true);
                                            }
                                          },
                                          itemBuilder: (_) => [
                                                if (!user.identityVerified)
                                                  PopupMenuItem(
                                                      value: 'verify',
                                                      child: Text(uiText(
                                                          context,
                                                          'Verify identity'))),
                                                if (user.active)
                                                  PopupMenuItem(
                                                      value: 'disable',
                                                      child: Text(uiText(
                                                          context,
                                                          'Disable account')))
                                                else
                                                  PopupMenuItem(
                                                      value: 'enable',
                                                      child: Text(uiText(
                                                          context,
                                                          'Re-enable account'))),
                                              ]),
                                    ));
                              }),
                            ],
                            const SizedBox(height: 40),
                          ])),
                ]));
          }),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(this.label, this.value, this.icon);
  final String label;
  final Object value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 215,
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Icon(icon, color: brandGreen, size: 28),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$value',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  Text(uiText(context, label),
                      style: const TextStyle(color: Colors.blueGrey))
                ])
              ]))));
}

class _PendingCard extends StatelessWidget {
  const _PendingCard(
      {required this.property,
      required this.onApprove,
      required this.onReject});
  final Property property;
  final VoidCallback onApprove, onReject;
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SizedBox(
                  width: 100,
                  height: 86,
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PropertyImage(
                          url: property.images.isEmpty
                              ? null
                              : property.images.first))),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(property.title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                        '${property.area}, ${property.city} • ${bdt(property.rent)} / month',
                        style: const TextStyle(color: Colors.blueGrey)),
                    Text(
                        uiText(context, 'Submitted by {name}',
                            {'name': property.ownerName}),
                        style: const TextStyle(color: Colors.blueGrey))
                  ]))
            ]),
            const SizedBox(height: 8),
            Text(property.description,
                maxLines: 3, overflow: TextOverflow.ellipsis),
            Align(
                alignment: Alignment.centerRight,
                child: Wrap(spacing: 8, children: [
                  TextButton(
                      onPressed: () => context.push('/property/${property.id}'),
                      child: Text(uiText(context, 'Review details'))),
                  OutlinedButton(
                      onPressed: onReject,
                      child: Text(uiText(context, 'Reject'))),
                  FilledButton(
                      onPressed: onApprove,
                      child: Text(uiText(context, 'Approve & verify')))
                ])),
          ])));
}

class _AdminListingCard extends StatelessWidget {
  const _AdminListingCard(
      {required this.property,
      required this.onFeature,
      required this.onApprove,
      required this.onReject});
  final Property property;
  final VoidCallback onFeature, onApprove, onReject;
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            SizedBox(
                width: 82,
                height: 75,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: PropertyImage(
                        url: property.images.isEmpty
                            ? null
                            : property.images.first))),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(property.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                      '${property.status} • ${property.area}, ${property.city} • ${bdt(property.rent)}',
                      style: const TextStyle(color: Colors.blueGrey))
                ])),
            PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'feature') onFeature();
                  if (value == 'approve') onApprove();
                  if (value == 'reject') onReject();
                },
                itemBuilder: (_) => [
                      if (property.status == 'approved')
                        PopupMenuItem(
                            value: 'feature',
                            child: Text(uiText(
                                context,
                                property.featured
                                    ? 'Remove featured'
                                    : 'Feature listing'))),
                      if (property.status != 'approved')
                        PopupMenuItem(
                            value: 'approve',
                            child: Text(uiText(context, 'Approve and verify'))),
                      if (property.status != 'rejected')
                        PopupMenuItem(
                            value: 'reject',
                            child: Text(uiText(context, 'Reject listing'))),
                    ]),
          ])));
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(
      {required this.report, required this.onDismiss, required this.onAction});
  final Json report;
  final VoidCallback onDismiss, onAction;
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                uiText(context, 'Listing #{id} • {reason}',
                    {'id': report['listing_id'], 'reason': report['reason']}),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            if (report['details'] != null)
              Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(report['details'].toString())),
            Align(
                alignment: Alignment.centerRight,
                child: Wrap(spacing: 8, children: [
                  TextButton(
                      onPressed: () =>
                          context.push('/property/${report['listing_id']}'),
                      child: Text(uiText(context, 'Open listing'))),
                  OutlinedButton(
                      onPressed: onDismiss,
                      child: Text(uiText(context, 'Dismiss'))),
                  FilledButton(
                      onPressed: onAction,
                      child: Text(uiText(context, 'Take action')))
                ])),
          ])));
}
