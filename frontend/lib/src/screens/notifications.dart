import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  late Future<List<Notice>> _request;
  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).notifications();
  }

  Future<void> _refresh() async {
    final f = ref.read(apiProvider).notifications();
    setState(() => _request = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _readAll() async {
    try {
      await ref.read(apiProvider).markAllRead();
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _open(Notice notice) async {
    if (notice.readAt == null) {
      try {
        await ref.read(apiProvider).markRead(notice.id);
      } catch (_) {}
    }
    if (!mounted) return;
    final conversationId = notice.payload['conversation_id'];
    final listingId = notice.payload['listing_id'];
    final appointmentId = notice.payload['appointment_id'];
    if (conversationId != null) {
      context.push('/messages/$conversationId');
    } else if (listingId != null) {
      context.push('/property/$listingId');
    } else if (appointmentId != null) {
      context.push('/visits');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(tr(context).notifications,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            actions: [
              TextButton(
                  onPressed: _readAll,
                  child: Text(uiText(context, 'Mark all read'))),
              const BrandActions()
            ]),
        body: FutureBuilder<List<Notice>>(
            future: _request,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: InlineNotice(
                            apiMessage(snapshot.error!,
                                'Notifications could not load.'),
                            onRetry: _refresh)));
              }
              if (!snapshot.hasData) return const LoadingPane();
              if (snapshot.data!.isEmpty) {
                return const Center(
                    child: InlineNotice(
                        'You are all caught up. New account updates will appear here.'));
              }
              return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: snapshot.data!.length,
                      itemBuilder: (context, index) {
                        final notice = snapshot.data![index];
                        return Card(
                            color: notice.readAt == null
                                ? const Color(0xffeff6f1)
                                : Colors.white,
                            margin: const EdgeInsets.only(bottom: 9),
                            child: ListTile(
                              leading: CircleAvatar(
                                  backgroundColor: Colors.white,
                                  child: Icon(_noticeIcon(notice.kind),
                                      color: brandGreen)),
                              title: Text(notice.title,
                                  style: TextStyle(
                                      fontWeight: notice.readAt == null
                                          ? FontWeight.w800
                                          : FontWeight.w600)),
                              subtitle: Text(
                                  '${notice.body}\n${humanDate(notice.createdAt)}',
                                  maxLines: 3),
                              isThreeLine: true,
                              onTap: () => _open(notice),
                            ));
                      }));
            }),
      );
}

IconData _noticeIcon(String kind) {
  if (kind.contains('message')) return Icons.chat_bubble_outline;
  if (kind.contains('visit')) return Icons.calendar_month_outlined;
  if (kind.contains('listing')) return Icons.home_work_outlined;
  return Icons.notifications_none;
}

class VisitsScreen extends ConsumerStatefulWidget {
  const VisitsScreen({super.key});
  @override
  ConsumerState<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends ConsumerState<VisitsScreen> {
  late Future<List<VisitRequest>> _request;
  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).appointments();
  }

  Future<void> _refresh() async {
    final f = ref.read(apiProvider).appointments();
    setState(() => _request = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _setStatus(VisitRequest visit, String status) async {
    try {
      await ref.read(apiProvider).updateVisit(visit.id, status);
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
    return Scaffold(
      appBar: AppBar(
          title: Text(tr(context).appointments,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: session == null
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(context).signInToContinue),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.push('/account'),
                  child: Text(tr(context).login))
            ]))
          : FutureBuilder<List<VisitRequest>>(
              future: _request,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: InlineNotice(
                              apiMessage(snapshot.error!,
                                  'Visit requests could not load.'),
                              onRetry: _refresh)));
                }
                if (!snapshot.hasData) return const LoadingPane();
                if (snapshot.data!.isEmpty) {
                  return const Center(
                      child: InlineNotice(
                          'Visit requests you make or receive will appear here.'));
                }
                return RefreshIndicator(
                    onRefresh: _refresh,
                    child:
                        ListView(padding: const EdgeInsets.all(18), children: [
                      ConstrainedPage(
                          padding: EdgeInsets.zero,
                          child: Column(
                              children: snapshot.data!.map((visit) {
                            final isOwner = visit.ownerId == session.user.id;
                            return Card(
                                margin: const EdgeInsets.only(bottom: 11),
                                child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            const Icon(
                                                Icons.calendar_month_outlined,
                                                color: brandGreen),
                                            const SizedBox(width: 9),
                                            Expanded(
                                                child: Text(
                                                    humanDate(visit.visitAt),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800))),
                                            Chip(
                                                label: Text(
                                                    visit.status.toUpperCase()))
                                          ]),
                                          const SizedBox(height: 6),
                                          Text(
                                              'Listing #${visit.listingId} • ${isOwner ? 'Tenant' : 'Property owner'} account'),
                                          if (visit.note?.isNotEmpty == true)
                                            Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 6),
                                                child: Text(visit.note!)),
                                          if (visit.visitAt != null)
                                            Text(
                                                TimeOfDay.fromDateTime(visit
                                                        .visitAt!
                                                        .toLocal())
                                                    .format(context),
                                                style: const TextStyle(
                                                    color: Colors.blueGrey)),
                                          const SizedBox(height: 8),
                                          Align(
                                              alignment: Alignment.centerRight,
                                              child:
                                                  Wrap(spacing: 6, children: [
                                                if (isOwner &&
                                                    visit.status ==
                                                        'requested') ...[
                                                  OutlinedButton(
                                                      onPressed: () =>
                                                          _setStatus(visit,
                                                              'declined'),
                                                      child: Text(uiText(
                                                          context, 'Decline'))),
                                                  FilledButton(
                                                      onPressed: () =>
                                                          _setStatus(visit,
                                                              'confirmed'),
                                                      child: Text(uiText(
                                                          context, 'Confirm'))),
                                                ],
                                                if (isOwner &&
                                                    visit.status == 'confirmed')
                                                  FilledButton(
                                                      onPressed: () =>
                                                          _setStatus(visit,
                                                              'completed'),
                                                      child: Text(uiText(
                                                          context,
                                                          'Mark complete'))),
                                                if (!isOwner &&
                                                    visit.status == 'requested')
                                                  TextButton(
                                                      onPressed: () =>
                                                          _setStatus(visit,
                                                              'cancelled'),
                                                      child: Text(uiText(
                                                          context,
                                                          'Cancel request'))),
                                              ])),
                                        ])));
                          }).toList()))
                    ]));
              }),
    );
  }
}
