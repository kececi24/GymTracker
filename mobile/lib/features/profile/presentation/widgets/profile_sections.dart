import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_action_card.dart';
import '../../../onboarding/data/onboarding_options.dart';

import 'profile_card.dart';

class ProfileAppearance extends StatelessWidget {
  const ProfileAppearance({
    super.key,
    required this.themeMode,
    required this.onThemeSelected,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ProfileCard(
        child: Column(
          children: [
            const SectionHeading(title: 'Appearance'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ThemeButton(
                    mode: ThemeMode.dark,
                    label: 'Dark',
                    icon: Icons.dark_mode_outlined,
                    selected: themeMode == ThemeMode.dark,
                    onTap: onThemeSelected,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeButton(
                    mode: ThemeMode.light,
                    label: 'Light',
                    icon: Icons.light_mode_outlined,
                    selected: themeMode == ThemeMode.light,
                    onTap: onThemeSelected,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeButton(
                    mode: ThemeMode.system,
                    label: 'System',
                    icon: Icons.devices_outlined,
                    selected: themeMode == ThemeMode.system,
                    onTap: onThemeSelected,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileAccountDetails extends StatelessWidget {
  const ProfileAccountDetails({
    super.key,
    required this.profile,
    required this.email,
    required this.imperial,
    required this.remindersSummary,
    required this.onEdit,
  });

  final Map<String, dynamic>? profile;
  final String? email;
  final bool imperial;
  final String remindersSummary;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ProfileCard(
        child: Column(
          children: [
            const SectionHeading(title: 'Account Profile'),
            const SizedBox(height: 12),
            _profileValue(
              context,
              'Email',
              email ?? profile?['email'] as String? ?? '—',
            ),
            _profileValue(context, 'Age', '${profile?['age'] ?? '—'}'),
            _profileValue(
              context,
              'Sex',
              sexLabelForId(profile?['sex'] as String? ?? ''),
            ),
            _profileValue(
              context,
              'Height',
              displayHeight(profile?['heightCm'] as num?, imperial: imperial),
            ),
            _profileValue(
              context,
              'Weight',
              displayWeight(profile?['weightKg'] as num?, imperial: imperial),
            ),
            _profileValue(
              context,
              'Equipment',
              profile?['availableEquipment'] as String? ?? '—',
            ),
            _profileValue(
              context,
              'Styles',
              (profile?['preferredTrainingStyles'] as String?)
                          ?.trim()
                          .isNotEmpty ==
                      true
                  ? profile!['preferredTrainingStyles'] as String
                  : '—',
            ),
            _profileValue(context, 'Reminders', remindersSummary),
            const SizedBox(height: 10),
            GymActionCard(
              title: 'EDIT PROFILE',
              subtitle: 'Update your account details',
              icon: Icons.edit_outlined,
              onTap: onEdit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileValue(BuildContext context, String label, String value) {
    final colors = context.gym;
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GymTypography.body(fontSize: 11, color: colors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GymTypography.body(fontSize: 12, color: colors.text),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 12, color: colors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileGoalsSummary extends StatelessWidget {
  const ProfileGoalsSummary({
    super.key,
    required this.goal,
    required this.loaded,
    required this.onManage,
    required this.onEditGoal,
  });

  final String? goal;
  final bool loaded;
  final VoidCallback? onManage;
  final VoidCallback? onEditGoal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ProfileCard(
        child: Column(
          children: [
            const SectionHeading(title: 'Goals & Preferences'),
            const SizedBox(height: 12),
            _GoalRow(goal: goal, loaded: loaded, onEdit: onEditGoal),
            const SizedBox(height: 10),
            GymActionCard(
              actionKey: const ValueKey('profile-manage-goals-prefs'),
              title: 'GOALS & PREFERENCES',
              subtitle: 'Manage goals, equipment & reminders',
              icon: Icons.tune_outlined,
              onTap: onManage,
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileGymStory extends StatelessWidget {
  const ProfileGymStory({
    super.key,
    required this.story,
    required this.onDismiss,
  });

  final String story;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Padding(
      key: const Key('profile-gym-story-card'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: ProfileCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(
              title: 'Your Gym Story',
              trailing: Text(
                'Shown once',
                style: GymTypography.body(fontSize: 12, color: colors.accent),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              story,
              style: GymTypography.body(
                fontSize: 13.5,
                color: colors.text,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_outlined,
                  size: 16,
                  color: colors.accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Used privately by AI Coach to personalize your progress.',
                    style: GymTypography.body(
                      fontSize: 11.5,
                      color: colors.muted,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('profile-dismiss-gym-story'),
                  onPressed: onDismiss,
                  child: const Text('Got it'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton({
    required this.mode,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool selected;
  final ValueChanged<ThemeMode> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final foreground = selected ? colors.accent : colors.muted;
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      selected: selected,
      label: '$label theme',
      child: InkWell(
        onTap: () => onTap(mode),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? colors.accent.withValues(alpha: 0.10)
                : colors.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.hairline,
            ),
          ),
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: GymTypography.display(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.display(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.goal,
    required this.loaded,
    required this.onEdit,
  });

  final String? goal;
  final bool loaded;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final savedGoal = goal?.trim();
    final hasGoal = savedGoal != null && savedGoal.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: loaded && hasGoal ? onEdit : null,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    !loaded
                        ? 'Goal unavailable'
                        : hasGoal
                        ? savedGoal
                        : 'No training goal set',
                    style: GymTypography.display(
                      fontSize: 14,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasGoal
                        ? 'Saved to your profile'
                        : 'Add a goal in your profile',
                    style: GymTypography.body(
                      fontSize: 10,
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (onEdit != null)
          TextButton(
            onPressed: onEdit,
            child: Text(
              hasGoal ? 'EDIT' : 'ADD',
              style: GymTypography.display(fontSize: 11, color: colors.accent),
            ),
          ),
      ],
    );
  }
}
