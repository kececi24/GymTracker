import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../application/coach_models.dart';
import '../../application/coach_purpose.dart';
import '../../data/coach_repository.dart';

/// Hub-level controls for the existing per-purpose data permissions.
class CoachPermissionsSheet extends ConsumerStatefulWidget {
  const CoachPermissionsSheet({super.key});

  @override
  ConsumerState<CoachPermissionsSheet> createState() =>
      _CoachPermissionsSheetState();
}

class _CoachPermissionsSheetState extends ConsumerState<CoachPermissionsSheet> {
  Map<CoachPurpose, CoachPermissionState> _permissions = {};
  CoachPurpose? _busyPurpose;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final permissions = await ref
          .read(coachRepositoryProvider)
          .listPermissions();
      if (!mounted) return;
      setState(() {
        _permissions = {for (final item in permissions) item.purpose: item};
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load data access settings.';
      });
    }
  }

  Future<void> _change(CoachPurpose purpose, {required bool grant}) async {
    if (_busyPurpose != null) return;
    setState(() {
      _busyPurpose = purpose;
      _error = null;
    });
    try {
      final repo = ref.read(coachRepositoryProvider);
      final updated = grant
          ? await repo.updatePermission(purpose, granted: true)
          : await repo.revokePermission(purpose);
      if (!mounted) return;
      setState(() {
        _permissions[purpose] = updated;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not update access. Try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _busyPurpose = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final maxHeight = MediaQuery.sizeOf(context).height * .86;
    return Container(
      key: const Key('coach-permissions-sheet'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shield_outlined,
                      color: colors.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'DATA ACCESS',
                      style: GymTypography.display(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('coach-permissions-close'),
                    tooltip: 'Close data access settings',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: colors.text),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Choose which coach can use your saved goals and workout data. Chat remains available with limited context when access is off.',
                style: GymTypography.body(
                  fontSize: 13,
                  height: 1.4,
                  color: colors.muted,
                ),
              ),
              const SizedBox(height: 20),
              if (_loading)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: CircularProgressIndicator(color: colors.accent),
                  ),
                )
              else ...[
                if (_error != null) ...[
                  Container(
                    key: const Key('coach-permissions-error'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.red.withValues(alpha: .5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error!,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.text,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_permissions.isNotEmpty)
                  for (final config in coachPurposeConfigs) ...[
                    _permissionCard(context, config),
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionCard(BuildContext context, CoachPurposeConfig config) {
    final colors = context.gym;
    final accent = config.accentColor(colors);
    final current =
        _permissions[config.purpose] ??
        CoachPermissionState(
          purpose: config.purpose,
          status: 'unset',
          granted: false,
        );
    final granted = current.granted;
    final busy = _busyPurpose == config.purpose;
    final status = switch (current.status) {
      'granted' => 'ACCESS ON',
      'declined' => 'NOT ALLOWED',
      'revoked' => 'ACCESS REVOKED',
      _ => 'NOT SET',
    };
    return Container(
      key: Key('coach-permission-${config.purpose.apiValue}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(config.icon, color: accent, size: 21),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  config.title,
                  style: GymTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
              ),
              Text(
                status,
                style: GymTypography.display(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .5,
                  color: granted ? accent : colors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            config.permissionDescription,
            style: GymTypography.body(
              fontSize: 12,
              height: 1.35,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Material(
              color: granted
                  ? Colors.transparent
                  : accent.withValues(alpha: .12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: accent.withValues(alpha: .6)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('coach-permission-action-${config.purpose.apiValue}'),
                onTap: _busyPurpose == null
                    ? () => _change(config.purpose, grant: !granted)
                    : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      widthFactor: 1,
                      child: busy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: accent,
                              ),
                            )
                          : Text(
                              granted ? 'Revoke access' : 'Allow access',
                              style: GymTypography.body(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
