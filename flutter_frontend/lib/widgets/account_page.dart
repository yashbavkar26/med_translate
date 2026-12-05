import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.child, this.showBack = false});

  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return Scaffold(
      appBar: showBack ? AppBar() : null,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, showBack ? 8 : 32, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 468),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: palette.panel(),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.primaryColor,
          borderRadius: BorderRadius.circular(size / 4),
        ),
        child: Icon(
          Icons.monitor_heart_outlined,
          size: size * .59,
          color: palette.onPrimary,
        ),
      ),
    );
  }
}
