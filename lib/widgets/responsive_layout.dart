import 'package:flutter/material.dart';

/// Centers content within a clean maximum width so mobile-first screens look
/// crisp and intentional on tablets and desktop web browsers too.
class BinnyResponsiveBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const BinnyResponsiveBody({
    super.key,
    required this.child,
    this.maxWidth = 560,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
