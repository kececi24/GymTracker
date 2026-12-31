import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../data/plan_timezone.dart';
import '../../domain/joint_workouts.dart';
import 'plan_styles.dart';

/// Who was invited to one of the user's sessions, and their answers.
class JointSessionPanel extends StatelessWidget {
  const JointSessionPanel({
    required this.sessionId,
    required this.invitations,
    required this.onInvite,
    super.key,
  });

  final String sessionId;
  final List<JointInvitation> invitations;

  /// `null` when the session can no longer be shared.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    if (invitations.isEmpty && onInvite == null) return const SizedBox.shrink();
    final colors = context.gym;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 9),
      child: GymViaCard(
        key: ValueKey('joint-session-$sessionId'),
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final invitation in invitations)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 6, 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.group_outlined,
                        size: 17,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          invitation.participantName,
                          style: planBody(
                            context,
                            13,
                            color: colors.text,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        invitation.statusLabel,
                        style: planBody(context, 12),
                      ),
                    ],
                  ),
                ),
              ),
            if (onInvite != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: ValueKey('joint-invite-$sessionId'),
                  onPressed: onInvite,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: colors.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  icon: const Icon(Icons.person_add_alt, size: 18),
                  label: const Text('Invite a friend'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A session someone else organized and invited the user to.
class JointInvitationCard extends StatelessWidget {
  const JointInvitationCard({
    required this.invitation,
    required this.timezone,
    required this.saving,
    required this.onRespond,
    required this.onCancel,
    super.key,
  });

  final JointInvitation invitation;
  final String timezone;
  final bool saving;
  final void Function(JointInvitation, {required bool accept}) onRespond;
  final ValueChanged<JointInvitation> onCancel;

  String get _status => invitation.isCompleted && !invitation.isCancelled
      ? 'Finished by ${invitation.participantName}'
      : invitation.statusLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final id = invitation.id;
    final start = planLocalNow(timezone, instant: invitation.startAtUtc);
    final time = TimeOfDay.fromDateTime(start).format(context);
    return Container(
      key: ValueKey('joint-invitation-$id'),
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: planCard(
        context,
        border: colors.accent.withValues(alpha: .28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'JOINT WORKOUT',
            style: planDisplay(context, 10, color: colors.accent, spacing: 1),
          ),
          const SizedBox(height: 5),
          Text(
            invitation.programName ?? 'Workout',
            style: planDisplay(context, 16),
          ),
          const SizedBox(height: 4),
          Text(
            'With ${invitation.participantName} · $time',
            style: planBody(context, 12),
          ),
          const SizedBox(height: 4),
          Text(
            _status,
            key: ValueKey('joint-status-$id'),
            style: planBody(
              context,
              12,
              color: colors.text,
              weight: FontWeight.w600,
            ),
          ),
          if (invitation.canRespond) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: ValueKey('joint-accept-$id'),
                    onPressed: saving
                        ? null
                        : () => onRespond(invitation, accept: true),
                    style: FilledButton.styleFrom(
                      backgroundColor: GymModeSwitch.selectedFill(context),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Accept'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: ValueKey('joint-decline-$id'),
                    onPressed: saving
                        ? null
                        : () => onRespond(invitation, accept: false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Decline'),
                  ),
                ),
              ],
            ),
          ] else if (invitation.canCancel) ...[
            const SizedBox(height: 6),
            Text(
              'Log your own sets from Workout. Your log stays separate.',
              style: planBody(context, 12),
            ),
            TextButton(
              key: ValueKey('joint-cancel-$id'),
              onPressed: saving ? null : () => onCancel(invitation),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
              ),
              child: const Text('Cancel for everyone'),
            ),
          ],
        ],
      ),
    );
  }
}

class JointLoadError extends StatelessWidget {
  const JointLoadError({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      'Joint workouts could not be updated. Pull down to try again.',
      style: planBody(context, 12),
    ),
  );
}
