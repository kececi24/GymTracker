import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../auth/widgets/auth_widgets.dart';
import '../onboarding/presentation/widgets/onboarding_widgets.dart';
import 'goals_preferences_models.dart';
import 'goals_preferences_repository.dart';

/// Native OS-style privacy and tracking access content used both after
/// Onboarding Summary and as a standalone full-screen Privacy scene from Profile.
class PrivacyAccessContent extends StatelessWidget {
  const PrivacyAccessContent({
    required this.allowTracking,
    required this.allowFriendRequests,
    required this.allowWorkoutSharing,
    required this.onAllowTrackingChanged,
    required this.onAllowFriendRequestsChanged,
    required this.onAllowWorkoutSharingChanged,
    this.scale = 1.0,
    super.key,
  });

  final bool allowTracking;
  final bool allowFriendRequests;
  final bool allowWorkoutSharing;
  final ValueChanged<bool> onAllowTrackingChanged;
  final ValueChanged<bool> onAllowFriendRequestsChanged;
  final ValueChanged<bool> onAllowWorkoutSharingChanged;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return Column(
      children: [
        SizedBox(height: 10 * s),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 112 * s,
              height: 112 * s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(alpha: .08),
                border: Border.all(color: colors.accent.withValues(alpha: .16)),
              ),
            ),
            Container(
              width: 76 * s,
              height: 76 * s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(alpha: .14),
              ),
              child: Icon(
                Icons.verified_user_outlined,
                color: colors.accent,
                size: 36 * s,
              ),
            ),
          ],
        ),
        SizedBox(height: 18 * s),
        StepTitle(
          eyebrow: 'Privacy & Access',
          title: 'Your privacy, your control',
          subtitle:
              'Choose whether GymTracker can record optional app diagnostics or connect you with friends. You can change these anytime in Profile.',
          centered: true,
          scale: s,
        ),
        SizedBox(height: 20 * s),
        _PrivacyToggleTile(
          tileKey: const ValueKey('privacy-toggle-tracking'),
          icon: Icons.track_changes_outlined,
          title: 'App activity & tracking',
          subtitle: allowTracking
              ? 'Allowed — optional diagnostics help improve reliability.'
              : 'Ask app not to track — no cross-app or usage tracking.',
          value: allowTracking,
          onChanged: onAllowTrackingChanged,
          scale: s,
        ),
        SizedBox(height: 10 * s),
        _PrivacyToggleTile(
          tileKey: const ValueKey('privacy-toggle-friends'),
          icon: Icons.people_outline,
          title: 'Friend requests',
          subtitle: allowFriendRequests
              ? 'Allowed — other trainees can send you friend requests.'
              : 'Blocked — no incoming friend requests.',
          value: allowFriendRequests,
          onChanged: onAllowFriendRequestsChanged,
          scale: s,
        ),
        SizedBox(height: 10 * s),
        _PrivacyToggleTile(
          tileKey: const ValueKey('privacy-toggle-sharing'),
          icon: Icons.share_outlined,
          title: 'Private workout sharing',
          subtitle: allowWorkoutSharing
              ? 'Allowed — you still confirm and can revoke every share.'
              : 'Off — completed workouts stay private to your account.',
          value: allowWorkoutSharing,
          onChanged: onAllowWorkoutSharingChanged,
          scale: s,
        ),
      ],
    );
  }
}

class _PrivacyToggleTile extends StatelessWidget {
  const _PrivacyToggleTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.scale,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final s = scale;
    return SelectablePanel(
      selected: value,
      scale: s,
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          Container(
            width: 42 * s,
            height: 42 * s,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: value ? colors.accent.withValues(alpha: .14) : colors.fill,
              borderRadius: BorderRadius.circular(12 * s),
            ),
            child: Icon(
              icon,
              color: value ? colors.accent : colors.muted,
              size: 21 * s,
            ),
          ),
          SizedBox(width: 12 * s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 13.5 * s,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2 * s),
                Text(
                  subtitle,
                  style: GymTypography.body(
                    color: colors.muted,
                    fontSize: 11.5 * s,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: tileKey,
            value: value,
            activeThumbColor: colors.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Standalone full-screen native Privacy & Access scene opened from Profile.
class PrivacyAccessScreen extends ConsumerStatefulWidget {
  const PrivacyAccessScreen({
    required this.initialAllowTracking,
    required this.initialAllowFriendRequests,
    required this.initialAllowWorkoutSharing,
    super.key,
  });

  final bool initialAllowTracking;
  final bool initialAllowFriendRequests;
  final bool initialAllowWorkoutSharing;

  @override
  ConsumerState<PrivacyAccessScreen> createState() =>
      _PrivacyAccessScreenState();
}

class _PrivacyAccessScreenState extends ConsumerState<PrivacyAccessScreen> {
  late bool _allowTracking = widget.initialAllowTracking;
  late bool _allowFriendRequests = widget.initialAllowFriendRequests;
  late bool _allowWorkoutSharing = widget.initialAllowWorkoutSharing;
  bool _saving = false;
  String? _error;

  Future<void> _save({
    required bool tracking,
    required bool friends,
    required bool sharing,
  }) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(goalsPreferencesRepositoryProvider)
          .updatePreferences({
            'allowTracking': tracking,
            'allowFriendRequests': friends,
            'allowWorkoutSharing': sharing,
          });
      if (!mounted) return;
      Navigator.pop<UserPreferences>(context, saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save privacy preferences. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;
    return Scaffold(
      key: const ValueKey('privacy-access-screen'),
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'PRIVACY & ACCESS',
          style: GymTypography.display(fontSize: 18, color: colors.text),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: PrivacyAccessContent(
                  allowTracking: _allowTracking,
                  allowFriendRequests: _allowFriendRequests,
                  allowWorkoutSharing: _allowWorkoutSharing,
                  onAllowTrackingChanged: (v) =>
                      setState(() => _allowTracking = v),
                  onAllowFriendRequestsChanged: (v) =>
                      setState(() => _allowFriendRequests = v),
                  onAllowWorkoutSharingChanged: (v) =>
                      setState(() => _allowWorkoutSharing = v),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              decoration: BoxDecoration(
                color: colors.background,
                border: Border(top: BorderSide(color: colors.hairline)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: errorColor,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: GymTypography.body(
                                color: errorColor,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  AuthPrimaryButton(
                    buttonKey: const ValueKey('privacy-save-button'),
                    label: 'SAVE PRIVACY CHOICES',
                    isLoading: _saving,
                    onPressed: _saving
                        ? null
                        : () => _save(
                            tracking: _allowTracking,
                            friends: _allowFriendRequests,
                            sharing: _allowWorkoutSharing,
                          ),
                    scale: 1.0,
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const ValueKey('privacy-keep-all-private'),
                    onPressed: _saving
                        ? null
                        : () => _save(
                            tracking: false,
                            friends: false,
                            sharing: false,
                          ),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(
                      'Keep All Private',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 13,
                      ),
                    ),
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
