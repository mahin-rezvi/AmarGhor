import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});
  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  Future<List<Conversation>>? _request;
  @override
  void initState() {
    super.initState();
    if (ref.read(authProvider) != null) {
      _request = ref.read(apiProvider).conversations();
    }
  }

  Future<void> _refresh() async {
    final request = ref.read(apiProvider).conversations();
    setState(() => _request = request);
    try {
      await request;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(
          title: Text(tr(context).messages,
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
          : FutureBuilder<List<Conversation>>(
              future: _request,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: InlineNotice(
                              apiMessage(
                                  snapshot.error!, 'Messages could not load.'),
                              onRetry: _refresh)));
                }
                if (!snapshot.hasData) return const LoadingPane();
                if (snapshot.data!.isEmpty) {
                  return const Center(
                      child: InlineNotice(
                          'Start a conversation from a property page to contact its owner.',
                          icon: Icons.chat_bubble_outline));
                }
                return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: snapshot.data!.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 7),
                        itemBuilder: (context, i) {
                          final conversation = snapshot.data![i];
                          return Card(
                              child: ListTile(
                            leading: const CircleAvatar(
                                backgroundColor: Color(0xffe9f1ed),
                                child: Icon(Icons.home_work_outlined,
                                    color: brandGreen)),
                            title: Text(conversation.otherName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(conversation.title),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context
                                .push('/messages/${conversation.id}')
                                .then((_) => _refresh()),
                          ));
                        }));
              }),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 700
          ? const MainNavigation(selectedIndex: 3)
          : null,
    );
  }
}

class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  late Future<List<ChatMessage>> _request;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  bool _sending = false;
  String? _socketError;

  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).messages(widget.id);
    _connect();
  }

  void _connect() {
    try {
      _channel = WebSocketChannel.connect(
          ref.read(apiProvider).conversationSocket(widget.id));
      _subscription = _channel!.stream.listen((event) {
        try {
          final data = jsonDecode(event.toString());
          if (data is Map && data['type'] == 'message' && mounted) {
            setState(
                () => _request = ref.read(apiProvider).messages(widget.id));
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scroll.hasClients) {
                _scroll.animateTo(_scroll.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut);
              }
            });
          }
        } catch (_) {}
      }, onError: (_) {
        if (mounted) {
          setState(() => _socketError =
              'Live updates are unavailable. You can still send messages.');
        }
      }, onDone: () {
        if (mounted) {
          setState(() => _socketError =
              'Live connection closed. Pull down to refresh messages.');
        }
      });
    } catch (_) {
      _socketError =
          'Live connection is unavailable. Messages still work over the API.';
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _channel?.sink.close();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final value = _composer.text.trim();
    if (value.isEmpty || _sending) return;
    _composer.clear();
    setState(() => _sending = true);
    try {
      await ref.read(apiProvider).sendMessage(widget.id, value);
      setState(() => _request = ref.read(apiProvider).messages(widget.id));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
        }
      });
    } catch (error) {
      _composer.text = value;
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider)?.user;
    return Scaffold(
      appBar: AppBar(
          title: Text(uiText(context, 'Property conversation'),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: user == null
          ? Center(
              child: FilledButton(
                  onPressed: () => context.push('/account'),
                  child: Text(tr(context).login)))
          : Column(children: [
              if (_socketError != null)
                MaterialBanner(
                    content: Text(uiText(context, _socketError!)),
                    leading: const Icon(Icons.wifi_off_outlined),
                    actions: [
                      TextButton(
                          onPressed: () {
                            setState(() => _socketError = null);
                            _connect();
                          },
                          child: Text(uiText(context, 'Reconnect')))
                    ]),
              Expanded(
                  child: FutureBuilder<List<ChatMessage>>(
                      future: _request,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                              child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: InlineNotice(
                                      apiMessage(snapshot.error!,
                                          'Conversation could not load.'),
                                      onRetry: () => setState(() => _request =
                                          ref
                                              .read(apiProvider)
                                              .messages(widget.id)))));
                        }
                        if (!snapshot.hasData) return const LoadingPane();
                        final items = snapshot.data!;
                        return ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                            itemCount: items.length,
                            itemBuilder: (context, i) {
                              final message = items[i];
                              final mine = message.senderId == user.id;
                              return Align(
                                  alignment: mine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    constraints: BoxConstraints(
                                        maxWidth: MediaQuery.sizeOf(context)
                                                .width
                                                .clamp(0, 650) *
                                            .78),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 15, vertical: 11),
                                    decoration: BoxDecoration(
                                        color: mine ? brandGreen : Colors.white,
                                        borderRadius: BorderRadius.only(
                                            topLeft: const Radius.circular(17),
                                            topRight: const Radius.circular(17),
                                            bottomLeft:
                                                Radius.circular(mine ? 17 : 4),
                                            bottomRight: Radius.circular(
                                                mine ? 4 : 17))),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(message.body,
                                              style: TextStyle(
                                                  color: mine
                                                      ? Colors.white
                                                      : brandInk,
                                                  height: 1.4)),
                                          const SizedBox(height: 4),
                                          Text(
                                              message.createdAt == null
                                                  ? ''
                                                  : TimeOfDay.fromDateTime(
                                                          message.createdAt!
                                                              .toLocal())
                                                      .format(context),
                                              style: TextStyle(
                                                  color: mine
                                                      ? Colors.white70
                                                      : Colors.blueGrey,
                                                  fontSize: 10))
                                        ]),
                                  ));
                            });
                      })),
              SafeArea(
                  top: false,
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Row(children: [
                        Expanded(
                            child: TextField(
                                controller: _composer,
                                minLines: 1,
                                maxLines: 4,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                                decoration: InputDecoration(
                                    hintText:
                                        uiText(context, 'Write a message…')))),
                        const SizedBox(width: 8),
                        IconButton.filled(
                            onPressed: _sending ? null : _send,
                            icon: _sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Icon(Icons.send_rounded)),
                      ]))),
            ]),
    );
  }
}
