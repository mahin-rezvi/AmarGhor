import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class ManageScreen extends ConsumerStatefulWidget {
  const ManageScreen({super.key});
  @override
  ConsumerState<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends ConsumerState<ManageScreen> {
  Future<List<Property>>? _request;
  @override
  void initState() {
    super.initState();
    if (ref.read(authProvider) != null) {
      _request = ref.read(apiProvider).myListings();
    }
  }

  Future<void> _refresh() async {
    final request = ref.read(apiProvider).myListings();
    setState(() => _request = request);
    try {
      await request;
    } catch (_) {}
  }

  Future<void> _availability(Property item, bool value) async {
    try {
      await ref.read(apiProvider).setAvailability(item.id, value);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _close(Property item) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(uiText(context, 'Close this listing?')),
              content: Text(uiText(context,
                  'It will be removed from public search, but its records will remain in your account.')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(uiText(context, 'Keep listing'))),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(uiText(context, 'Close listing')))
              ],
            ));
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(apiProvider).closeListing(item.id);
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _assignAgent(Property item) async {
    final idController = TextEditingController();
    final agentId = await showDialog<int>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(uiText(context, 'Authorize a property agent')),
              content: TextField(
                  controller: idController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: uiText(context, 'Agent account ID'),
                      helperText: uiText(context,
                          'Ask the agent for the account ID shown in their profile.'))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(uiText(context, 'Cancel'))),
                FilledButton(
                    onPressed: () =>
                        Navigator.pop(context, int.tryParse(idController.text)),
                    child: Text(uiText(context, 'Authorize')))
              ],
            ));
    idController.dispose();
    if (agentId == null || !mounted) return;
    try {
      await ref.read(apiProvider).authorizeAgent(item.id, agentId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(uiText(context, 'Agent access has been granted.'))));
      }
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
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(
          title: Text(tr(context).manage,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      floatingActionButton: session != null &&
              (session.role == 'landlord' || session.role == 'agent')
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/publish'),
              icon: const Icon(Icons.add_home_outlined),
              label: Text(tr(context).publish))
          : null,
      body: session == null
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(context).signInToContinue),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.push('/account'),
                  child: Text(tr(context).login))
            ]))
          : !(session.user.roles.contains('landlord') ||
                  session.user.roles.contains('agent'))
              ? Center(
                  child: ConstrainedPage(
                      maxWidth: 550,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.home_work_outlined,
                            size: 50, color: brandGreen),
                        const SizedBox(height: 12),
                        Text(
                            uiText(context,
                                'Add a landlord or agent role to publish and manage rental listings.'),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                            onPressed: () => context.push('/account'),
                            child:
                                Text(uiText(context, 'Manage account roles')))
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
                                      'Your listings could not load.'),
                                  onRetry: _refresh)));
                    }
                    if (!snapshot.hasData) return const LoadingPane();
                    final items = snapshot.data!;
                    if (items.isEmpty) {
                      return Center(
                          child: ConstrainedPage(
                              maxWidth: 550,
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.home_work_outlined,
                                        size: 50, color: brandGreen),
                                    const SizedBox(height: 12),
                                    Text(uiText(context,
                                        'You have not published a rental yet.')),
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                        onPressed: () =>
                                            context.push('/publish'),
                                        icon: const Icon(Icons.add),
                                        label: Text(tr(context).publish))
                                  ])));
                    }
                    return RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              ConstrainedPage(
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            runSpacing: 10,
                                            children: [
                                              Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                        uiText(context,
                                                            'Your properties'),
                                                        style: Theme.of(
                                                                context)
                                                            .textTheme
                                                            .headlineSmall
                                                            ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color:
                                                                    brandInk)),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                        '${items.length} listings',
                                                        style: const TextStyle(
                                                            color: Colors
                                                                .blueGrey))
                                                  ]),
                                              Wrap(spacing: 8, children: [
                                                OutlinedButton.icon(
                                                    onPressed: () =>
                                                        context.push('/visits'),
                                                    icon: const Icon(Icons
                                                        .calendar_month_outlined),
                                                    label: Text(tr(context)
                                                        .appointments)),
                                                if (session.role == 'admin')
                                                  OutlinedButton.icon(
                                                      onPressed: () => context
                                                          .push('/admin'),
                                                      icon: const Icon(Icons
                                                          .admin_panel_settings_outlined),
                                                      label: Text(
                                                          tr(context).admin))
                                              ]),
                                            ]),
                                        const SizedBox(height: 18),
                                        ...items.map((item) =>
                                            _ListingManagementCard(
                                              property: item,
                                              canAuthorize: item.ownerId ==
                                                      session.user.id &&
                                                  session.role == 'landlord',
                                              onEdit: () => context
                                                  .push(
                                                      '/publish?edit=${item.id}')
                                                  .then((_) => _refresh()),
                                              onAvailability: (value) =>
                                                  _availability(item, value),
                                              onClose: () => _close(item),
                                              onAssign: () =>
                                                  _assignAgent(item),
                                              compact: width < 650,
                                            )),
                                        const SizedBox(height: 70),
                                      ])),
                            ]));
                  },
                ),
    );
  }
}

class _ListingManagementCard extends StatelessWidget {
  const _ListingManagementCard(
      {required this.property,
      required this.canAuthorize,
      required this.onEdit,
      required this.onAvailability,
      required this.onClose,
      required this.onAssign,
      required this.compact});
  final Property property;
  final bool canAuthorize, compact;
  final VoidCallback onEdit, onClose, onAssign;
  final ValueChanged<bool> onAvailability;
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: compact ? 95 : 150,
                  height: compact ? 85 : 115,
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PropertyImage(
                          url: property.images.isEmpty
                              ? null
                              : property.images.first))),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(property.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: brandInk)),
                    const SizedBox(height: 5),
                    Text(
                        '${property.area}, ${property.city} • ${bdt(property.rent)} / month',
                        style: const TextStyle(color: Colors.blueGrey)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 7, children: [
                      Chip(
                          label: Text(property.status.toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.w700))),
                      if (property.moderationNote?.isNotEmpty == true)
                        Chip(
                            avatar: const Icon(Icons.info_outline, size: 14),
                            label: Text(property.moderationNote!,
                                overflow: TextOverflow.ellipsis)),
                    ]),
                  ])),
            ]),
            const Divider(height: 22),
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Switch(
                        value: property.available,
                        onChanged: property.status == 'closed'
                            ? null
                            : onAvailability),
                    const SizedBox(width: 5),
                    Text(uiText(context,
                        property.available ? 'Available' : 'Unavailable'))
                  ]),
                  Wrap(spacing: 3, children: [
                    TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(uiText(context, 'Edit'))),
                    if (canAuthorize)
                      TextButton.icon(
                          onPressed: onAssign,
                          icon: const Icon(Icons.group_add_outlined),
                          label: Text(uiText(context, 'Add agent'))),
                    TextButton.icon(
                        onPressed: onClose,
                        icon: const Icon(Icons.close_rounded),
                        label: Text(uiText(context, 'Close'))),
                  ]),
                ]),
          ])));
}
