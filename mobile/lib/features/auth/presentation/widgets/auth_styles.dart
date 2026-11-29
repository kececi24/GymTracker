import 'package:flutter/material.dart';

const authPage = Color(0xFF050508);
const authCard = Color(0xFF13131F);
const authText = Color(0xFFF0F0F8);
const authMuted = Color(0xFF77778F);
const authAccent = Color(0xFFFF3D00);
const authHairline = Color(0x1FFFFFFF);

class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0A0A14), authPage],
      ),
    ),
    child: Align(
      alignment: const Alignment(0.85, -0.9),
      child: Container(
        width: 220,
        height: 220,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [authAccent.withValues(alpha: .12), Colors.transparent],
          ),
        ),
      ),
    ),
  );
}
