import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/friend_sharing_repository.dart';
import '../../domain/friend_sharing_models.dart';

class GroupChats extends ConsumerStatefulWidget {
  const GroupChats({required this.uid, super.key});
  final String uid;

  @override
  ConsumerState<GroupChats> createState() => _GroupChatsState();
}

class _GroupChatsState extends ConsumerState<GroupChats> {
  late Future<List<ChatGroup>> groups;
  FriendSharingRepository get repository =>
      ref.read(friendSharingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    groups = repository.groups(widget.uid);
  }

  void reload() => setState(() => groups = repository.groups(widget.uid));

  Future<void> create() async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('New group'),
        content: TextField(
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Group name'),
          onChanged: (value) => name = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (name.isNotEmpty) Navigator.pop(dialog, name);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      await repository.createGroup(widget.uid, result);
      if (mounted) reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not create group. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(authControllerProvider).uid != widget.uid) {
      return const _Unavailable();
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Group chats'),
        actions: [
          IconButton(
            onPressed: reload,
            tooltip: 'Refresh groups',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: create,
        icon: const Icon(Icons.add),
        label: const Text('New group'),
      ),
      body: FutureBuilder<List<ChatGroup>>(
        future: groups,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: reload,
                child: const Text('Could not load groups. Retry'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.requireData;
          if (items.isEmpty) {
            return const Center(
              child: Text('Create a group to chat with friends.'),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              for (final group in items)
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.groups_outlined),
                  ),
                  title: Text(group.name),
                  subtitle: Text(
                    group.members.length == 1
                        ? 'Only you'
                        : '${group.members.length} members',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _Conversation(uid: widget.uid, group: group),
                      ),
                    );
                    if (mounted) reload();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: Text('This group is no longer available.')),
  );
}

class _Conversation extends ConsumerStatefulWidget {
  const _Conversation({required this.uid, required this.group});
  final String uid;
  final ChatGroup group;
  @override
  ConsumerState<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<_Conversation> {
  final draft = TextEditingController();
  final items = <ChatMessage>[];
  late final Timer timer;
  bool reading = false;
  bool sending = false;
  bool unavailable = false;
  bool hasOlder = false;
  bool initial = true;
  String? readError;
  String? sendError;

  FriendSharingRepository get repository =>
      ref.read(friendSharingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    read();
    timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        read();
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    draft.dispose();
    super.dispose();
  }

  void handleError(Object error, {bool posting = false}) {
    if (error is DioException &&
        const [403, 404].contains(error.response?.statusCode)) {
      unavailable = true;
      items.clear();
      draft.clear();
      timer.cancel();
    } else if (posting) {
      sendError = 'Could not send. Try again.';
    } else {
      readError = 'Could not load messages.';
    }
  }

  Future<void> read({bool older = false}) async {
    if (unavailable ||
        reading ||
        ref.read(authControllerProvider).uid != widget.uid) {
      return;
    }
    final after = !older && items.isNotEmpty ? items.first.id : null;
    reading = true;
    try {
      final page = await repository.messages(
        widget.uid,
        widget.group.id,
        before: older ? items.last.id : null,
        after: after,
      );
      if (!mounted || unavailable) return;
      if (after == null) {
        items.addAll(page);
        hasOlder = page.length == 30;
      } else {
        items.insertAll(0, page.reversed);
      }
      readError = null;
    } catch (error) {
      if (mounted) handleError(error);
    } finally {
      reading = false;
      if (mounted) setState(() => initial = false);
    }
  }

  Future<void> send() async {
    final text = draft.text.trim();
    if (sending || text.isEmpty) return;
    setState(() {
      sending = true;
      sendError = null;
    });
    try {
      await repository.sendMessage(widget.uid, widget.group.id, text);
      if (!mounted) return;
      draft.clear();
      await read();
    } catch (error) {
      if (mounted) handleError(error, posting: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(authControllerProvider).uid != widget.uid || unavailable) {
      return const _Unavailable();
    }
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.name),
        actions: [
          IconButton(
            tooltip: 'Members',
            icon: const Icon(Icons.group_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      _Members(uid: widget.uid, groupId: widget.group.id),
                ),
              );
              if (mounted) await read();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (readError != null)
              TextButton(onPressed: read, child: Text('$readError Retry')),
            Expanded(
              child: initial
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty && readError == null
                  ? const Center(child: Text('Send the first message.'))
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length + (hasOlder ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == items.length) {
                          return TextButton(
                            onPressed: () => read(older: true),
                            child: const Text('Load older messages'),
                          );
                        }
                        final message = items[index];
                        final mine = message.senderUid == widget.uid;
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .8,
                            ),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: mine
                                  ? colors.primaryContainer
                                  : colors.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${mine ? "You" : friendDisplayName(message.displayName)} · ${TimeOfDay.fromDateTime(message.sentAt).format(context)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium,
                                ),
                                Text(message.text),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (sendError != null) Text(sendError!),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: draft,
                      readOnly: sending,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: sending ? null : send,
                    tooltip: 'Send',
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Members extends ConsumerStatefulWidget {
  const _Members({required this.uid, required this.groupId});
  final String uid;
  final String groupId;
  @override
  ConsumerState<_Members> createState() => _MembersState();
}

class _MembersState extends ConsumerState<_Members> {
  ChatGroup? group;
  List<FriendConnection> friends = [];
  bool busy = true;
  bool failed = false;
  FriendSharingRepository get repository =>
      ref.read(friendSharingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh({String? member, bool include = false}) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (member != null) {
        await repository.changeMember(
          widget.uid,
          widget.groupId,
          member,
          include,
        );
      }
      if (!mounted) return;
      final groups = await repository.groups(widget.uid);
      if (!mounted) return;
      group = groups.where((g) => g.id == widget.groupId).firstOrNull;
      if (group?.creatorUid == widget.uid) {
        final connections = await repository.friends();
        friends = connections
            .where(
              (f) =>
                  f.status == FriendStatus.friend &&
                  !group!.members.containsKey(f.userUid),
            )
            .toList();
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(authControllerProvider).uid != widget.uid) {
      return const _Unavailable();
    }
    final current = group;
    if (!busy && !failed && current == null) return const _Unavailable();
    final creator = current?.creatorUid == widget.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Members')),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: TextButton(
                onPressed: refresh,
                child: const Text('Could not update members. Reload'),
              ),
            )
          : ListView(
              children: [
                for (final member in current!.members.entries)
                  ListTile(
                    title: Text(friendDisplayName(member.value)),
                    trailing: member.key == current.creatorUid
                        ? const Text('Creator')
                        : creator
                        ? IconButton(
                            tooltip: 'Remove ${member.value}',
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed: () => refresh(member: member.key),
                          )
                        : null,
                  ),
                if (creator) ...[
                  const Divider(),
                  const ListTile(title: Text('Add friends')),
                  if (friends.isEmpty)
                    const ListTile(title: Text('No more friends to add.')),
                  for (final friend in friends)
                    ListTile(
                      title: Text(friendDisplayName(friend.displayName)),
                      trailing: IconButton(
                        tooltip: 'Add ${friend.displayName}',
                        icon: const Icon(Icons.person_add_outlined),
                        onPressed: () =>
                            refresh(member: friend.userUid, include: true),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
