import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

import 'profile_card.dart';

class ProfileHeroCard extends StatelessWidget {
  const ProfileHeroCard({
    super.key,
    required this.photo,
    required this.displayName,
    required this.initials,
    required this.age,
    required this.subtitle,
    required this.onEditPhoto,
  });

  final Uint8List? photo;
  final String displayName;
  final String initials;
  final int? age;
  final String subtitle;
  final VoidCallback? onEditPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasPhoto = photo != null;
    final title = age != null && age! > 0 ? '$displayName, $age' : displayName;
    final foreground = hasPhoto ? Colors.white : colors.text;

    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        key: const Key('profile-hero-card'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .25 : .09),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              Image.memory(
                photo!,
                key: const Key('profile-hero-photo'),
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            else
              Container(
                key: const Key('profile-hero-fallback'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0xFF17172A), Color(0xFF090912)]
                        : const [Color(0xFFFFF1EA), Color(0xFFF1F1F7)],
                  ),
                ),
                child: CustomPaint(
                  painter: _ProfileGridPainter(colors.accent),
                  child: Center(
                    child: Text(
                      initials,
                      maxLines: 1,
                      style: GymTypography.display(
                        fontSize: 110,
                        fontWeight: FontWeight.w700,
                        color: colors.accent.withValues(
                          alpha: dark ? .18 : .14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (hasPhoto)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x18000000),
                      Color(0xE6000000),
                    ],
                    stops: [0.38, 0.60, 1],
                  ),
                ),
              ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                key: const ValueKey('profile-avatar-button'),
                tooltip: 'Change profile photo',
                onPressed: onEditPhoto,
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: hasPhoto
                      ? const Color(0x99000000)
                      : colors.card.withValues(alpha: .92),
                  foregroundColor: hasPhoto ? Colors.white : colors.accent,
                ),
                icon: const Icon(Icons.photo_camera_outlined),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    key: const Key('profile-hero-title'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 12,
                      color: hasPhoto
                          ? Colors.white.withValues(alpha: .86)
                          : colors.muted,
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

class _ProfileGridPainter extends CustomPainter {
  const _ProfileGridPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProfileGridPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class ProfilePhotoPrompt extends StatelessWidget {
  const ProfilePhotoPrompt({
    super.key,
    required this.onDismiss,
    required this.onAdd,
  });

  final VoidCallback onDismiss;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final iconBox = Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.add_a_photo_outlined, color: colors.accent, size: 20),
    );
    final promptText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add a profile photo',
          style: GymTypography.body(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Personalize your profile card anytime.',
          style: GymTypography.body(fontSize: 11.5, color: colors.muted),
        ),
      ],
    );
    final laterButton = TextButton(
      key: const Key('profile-dismiss-photo-prompt'),
      onPressed: onDismiss,
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      child: Text(
        'Later',
        style: GymTypography.body(fontSize: 12, color: colors.muted),
      ),
    );
    final addButton = FilledButton(
      key: const Key('profile-add-photo-action'),
      onPressed: onAdd,
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Text(
        'Add',
        style: GymTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  iconBox,
                  const SizedBox(width: 12),
                  Expanded(child: promptText),
                ],
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [laterButton, addButton],
                ),
              ),
            ],
          )
        : Row(
            children: [
              iconBox,
              const SizedBox(width: 12),
              Expanded(child: promptText),
              laterButton,
              addButton,
            ],
          );
    return Padding(
      key: const Key('profile-add-photo-prompt'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: ProfileCard(child: content),
    );
  }
}
