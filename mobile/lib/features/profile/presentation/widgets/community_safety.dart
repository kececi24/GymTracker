import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/community_safety_repository.dart';
import '../../domain/friend_sharing_models.dart';

bool _current(BuildContext context, WidgetRef ref, String uid) =>
    context.mounted && ref.read(authControllerProvider).uid == uid;

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<void> _openPolicy(BuildContext context, String url) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {
    // Show the fallback below if a browser is not available.
  }
  if (context.mounted) _notice(context, 'Could not open $url');
}

/// Consult server-side acceptance for the signed-in account, not a device flag.
Future<bool> ensureCommunityTerms(
  BuildContext context,
  WidgetRef ref,
  String uid,
) async {
  if (!_current(context, ref, uid)) return false;
  final api = ref.read(communitySafetyProvider);
  try {
    final terms = await api.terms(uid);
    if (!context.mounted || !_current(context, ref, uid)) return false;
    if (terms.accepted) return true;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Before you post'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'By posting, you agree to the Terms of Use and Community Guidelines. Harassment, threats, hateful or sexual abuse, and sharing private information without permission are not allowed.',
              ),
              TextButton(
                onPressed: () =>
                    _openPolicy(dialog, 'https://gymvia.app/terms-of-use/'),
                child: const Text('Terms of Use'),
              ),
              TextButton(
                onPressed: () => _openPolicy(
                  dialog,
                  'https://gymvia.app/community-guidelines/',
                ),
                child: const Text('Community Guidelines'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Agree and continue'),
          ),
        ],
      ),
    );
    if (agreed != true || !context.mounted || !_current(context, ref, uid)) {
      return false;
    }
    await api.accept(uid, terms.version);
    return context.mounted && _current(context, ref, uid);
  } catch (_) {
    if (context.mounted && _current(context, ref, uid)) {
      _notice(
        context,
        'Could not verify the community terms. Please try again.',
      );
    }
    return false;
  }
}

Future<bool> confirmBlockUser(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String targetUid,
  required String displayName,
}) async {
  if (uid == targetUid || !_current(context, ref, uid)) return false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Block ${friendDisplayName(displayName)}?'),
      content: const Text(
        'You will stop seeing each other’s group messages. Existing friend connections, shared workouts, and joint invitations between you will be removed. You can unblock this person in Friends.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted || !_current(context, ref, uid)) {
    return false;
  }
  try {
    await ref.read(communitySafetyProvider).block(uid, targetUid);
    if (!context.mounted || !_current(context, ref, uid)) return false;
    _notice(context, 'User blocked.');
    return true;
  } catch (_) {
    if (context.mounted && _current(context, ref, uid)) {
      _notice(context, 'Could not block this user. Try again.');
    }
    return false;
  }
}

class BlockedUsersButton extends ConsumerWidget {
  const BlockedUsersButton({
    super.key,
    required this.uid,
    required this.onChanged,
  });
  final String uid;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
    icon: const Icon(Icons.block),
    label: const Text('Blocked users'),
    onPressed: () async {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => _BlockedUsers(uid: uid)),
      );
      if (context.mounted && _current(context, ref, uid)) onChanged();
    },
  );
}

class _BlockedUsers extends ConsumerStatefulWidget {
  const _BlockedUsers({required this.uid});
  final String uid;
  @override
  ConsumerState<_BlockedUsers> createState() => _BlockedUsersState();
}

class _BlockedUsersState extends ConsumerState<_BlockedUsers> {
  late Future<List<({String uid, String name})>> users;
  final busy = <String>{};
  @override
  void initState() {
    super.initState();
    users = ref.read(communitySafetyProvider).blockedUsers(widget.uid);
  }

  void reload() => setState(
    () => users = ref.read(communitySafetyProvider).blockedUsers(widget.uid),
  );

  Future<void> unblock(String target) async {
    if (busy.contains(target) || !_current(context, ref, widget.uid)) return;
    setState(() => busy.add(target));
    try {
      await ref.read(communitySafetyProvider).unblock(widget.uid, target);
      if (!mounted || !_current(context, ref, widget.uid)) return;
      reload();
      _notice(
        context,
        'Unblocked. Previous friendships and shares were not restored.',
      );
    } catch (_) {
      if (mounted && _current(context, ref, widget.uid)) {
        _notice(context, 'Could not unblock. Try again.');
      }
    } finally {
      if (mounted) setState(() => busy.remove(target));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Blocked users')),
    body: ref.watch(authControllerProvider).uid != widget.uid
        ? const Center(child: Text('Sign in again to see your blocked users.'))
        : FutureBuilder<List<({String uid, String name})>>(
            future: users,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: reload,
                    child: const Text('Could not load blocked users. Retry'),
                  ),
                );
              }
              final list = snapshot.requireData;
              if (list.isEmpty) {
                return const Center(child: Text('No blocked users.'));
              }
              return ListView(
                children: [
                  for (final user in list)
                    ListTile(
                      title: Text(friendDisplayName(user.name)),
                      trailing: TextButton(
                        onPressed: busy.contains(user.uid)
                            ? null
                            : () => unblock(user.uid),
                        child: const Text('Unblock'),
                      ),
                    ),
                ],
              );
            },
          ),
  );
}
