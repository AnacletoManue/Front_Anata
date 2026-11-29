import 'package:flutter/material.dart';

class AnataLogo extends StatelessWidget {
  const AnataLogo({
    super.key,
    this.size = 56,
    this.withShadow = true,
  });

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: primary.withValues(alpha: 0.22), width: 1.5),
        boxShadow: withShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/anata-1.jpg',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.local_taxi,
            color: primary,
            size: size * 0.52,
          ),
        ),
      ),
    );
  }
}