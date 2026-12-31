import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/gym_theme.dart';
import '../../shared/rive/rive_theme_orb_button.dart';
import '../../shared/widgets/gymvia/tactile_pressable.dart';

/// Shared top chrome bar mirroring `gymvia-rive/screens/app_shell.rml`:
///   - Left: Biceps brand emblem (28x28) + active section title (tap -> Home)
///   - Right: Live 4-color `RiveThemeOrbButton`, circular `Friends` button,
///            and circular `Profile` button (`>= 48x48 dp` accessible targets).
class GymViaShellHeader extends StatelessWidget {
  const GymViaShellHeader({
    super.key,
    required this.title,
    required this.isFriendsSelected,
    required this.isProfileSelected,
    required this.onTapHome,
    required this.onTapFriends,
    required this.onTapProfile,
  });

  final String title;
  final bool isFriendsSelected;
  final bool isProfileSelected;
  final VoidCallback onTapHome;
  final VoidCallback onTapFriends;
  final VoidCallback onTapProfile;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.only(left: 18, right: 10),
            child: Row(
              children: [
                Expanded(
                  child: TactilePressable(
                    key: const Key('shell-brand-home'),
                    onTap: onTapHome,
                    haptic: TactileHaptic.selection,
                    semanticLabel: 'GymVia Home',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: colors.accent,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: [
                                  BoxShadow(
                                    color: colors.accent.withValues(alpha: 0.28),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Text(
                                'G',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  height: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Flexible(
                              child: ClipRect(
                                child: AnimatedSwitcher(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  switchInCurve: kGymViaEaseOut,
                                  switchOutCurve: Curves.easeIn,
                                  layoutBuilder: (currentChild, previousChildren) =>
                                      Stack(
                                        alignment: Alignment.centerLeft,
                                        children: [
                                          ...previousChildren,
                                          ?currentChild,
                                        ],
                                      ),
                                  transitionBuilder: (child, animation) {
                                    final slide = Tween<Offset>(
                                      begin: const Offset(0, 0.35),
                                      end: Offset.zero,
                                    ).animate(animation);
                                    return FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: slide,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Text(
                                    title,
                                    key: ValueKey<String>(title),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                      color: colors.text,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const SizedBox(
                  width: 44,
                  height: 48,
                  child: Center(child: RiveThemeOrbButton(size: 34)),
                ),
                _HeaderCircleAction(
                  buttonKey: const Key('dashboard-nav-Friends'),
                  semanticLabel: 'Friends',
                  selected: isFriendsSelected,
                  icon: Icons.people_outline_rounded,
                  selectedIcon: Icons.people_rounded,
                  isDark: isDark,
                  onTap: onTapFriends,
                ),
                _HeaderCircleAction(
                  buttonKey: const Key('dashboard-nav-Profile'),
                  semanticLabel: 'Profile',
                  selected: isProfileSelected,
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  isDark: isDark,
                  onTap: onTapProfile,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderCircleAction extends StatefulWidget {
  const _HeaderCircleAction({
    required this.buttonKey,
    required this.semanticLabel,
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    required this.isDark,
    required this.onTap,
  });

  final Key buttonKey;
  final String semanticLabel;
  final bool selected;
  final IconData icon;
  final IconData selectedIcon;
  final bool isDark;
  final VoidCallback onTap;

  @override
  State<_HeaderCircleAction> createState() => _HeaderCircleActionState();
}

class _HeaderCircleActionState extends State<_HeaderCircleAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final circleBg = widget.selected
        ? colors.accentSoft
        : (widget.isDark ? colors.card : Colors.white);
    final borderColor = widget.selected ? colors.accent : colors.hairline;
    final iconColor = widget.selected
        ? colors.accent
        : (widget.isDark ? colors.text : colors.accentDeep);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: GestureDetector(
        key: widget.buttonKey,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedScale(
              scale: _pressed ? 0.92 : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: kGymViaEaseOut,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: kGymViaEaseOut,
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: circleBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: widget.selected ? 1.5 : 1.3,
                  ),
                ),
                child: Icon(
                  widget.selected ? widget.selectedIcon : widget.icon,
                  size: 18,
                  color: iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
