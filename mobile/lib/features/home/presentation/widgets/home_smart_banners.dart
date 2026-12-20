import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';

/// Conditional smart banners (pending joint-workout invitations and offline sync queue).
class HomeSmartBanners extends StatelessWidget {
  const HomeSmartBanners({
    required this.pendingInvitations,
    required this.pendingSyncCount,
    required this.syncing,
    required this.respondingInvitationId,
    required this.onSyncNow,
    required this.onRespondInvitation,
    super.key,
  });

  final List<HomePendingInvitation> pendingInvitations;
  final int pendingSyncCount;
  final bool syncing;
  final String? respondingInvitationId;
  final VoidCallback onSyncNow;
  final void Function(String invitationId, String decision) onRespondInvitation;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      children: [
        if (pendingSyncCount > 0) ...[
          DashboardCard(
            key: const Key('home-offline-sync-banner'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: colors.amber.withValues(alpha: .10),
            borderColor: colors.amber.withValues(alpha: .32),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  color: colors.amber,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$pendingSyncCount ${pendingSyncCount == 1 ? 'workout' : 'workouts'} waiting to sync',
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colors.text,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('home-sync-now'),
                  onPressed: syncing ? null : onSyncNow,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.amber,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(48, 48),
                  ),
                  child: syncing
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.amber,
                            semanticsLabel: 'Syncing workouts',
                          ),
                        )
                      : Text(
                          'SYNC NOW',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.amber,
                            letterSpacing: .8,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (final invite in pendingInvitations) ...[
          DashboardCard(
            key: Key('home-joint-invite-${invite.invitationId}'),
            padding: const EdgeInsets.all(14),
            color: colors.accent.withValues(alpha: .08),
            borderColor: colors.accent.withValues(alpha: .28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.group_rounded, color: colors.accent, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'JOINT WORKOUT INVITE',
                        style: GymTypography.display(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: colors.accent,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    Text(
                      formatShortDateTime(invite.startAtUtc.toLocal()),
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  invite.programName == null
                      ? '${invite.ownerDisplayName} invited you to train together.'
                      : '${invite.ownerDisplayName} invited you to ${invite.programName}.',
                  style: GymTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: Key('home-invite-accept-${invite.invitationId}'),
                        onPressed: respondingInvitationId == invite.invitationId
                            ? null
                            : () => onRespondInvitation(
                                invite.invitationId,
                                'accepted',
                              ),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'ACCEPT',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: Key('home-invite-decline-${invite.invitationId}'),
                        onPressed: respondingInvitationId == invite.invitationId
                            ? null
                            : () => onRespondInvitation(
                                invite.invitationId,
                                'declined',
                              ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.text,
                          side: BorderSide(color: colors.hairline),
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'DECLINE',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
