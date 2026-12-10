import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Latar belakang gradasi biru lembut menuju putih dengan aksen ambient elegan untuk Web & Mobile.
class BlueWhiteBackground extends StatelessWidget {
  final Widget child;
  final bool useDeepHeroTop;

  const BlueWhiteBackground({
    super.key,
    required this.child,
    this.useDeepHeroTop = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: useDeepHeroTop
            ? AppColors.blueWhiteHeroGradient
            : AppColors.blueWhitePageGradient,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -120,
            top: -90,
            child: IgnorePointer(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.skyBlue.withValues(alpha: 0.14),
                      AppColors.skyBlue.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: -100,
            bottom: 40,
            child: IgnorePointer(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primaryLight.withValues(alpha: 0.08),
                      AppColors.primaryLight.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// AppBar dengan gradasi biru elegan dan teks putih bersih.
class BlueGradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;

  const BlueGradientAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.bottom,
  });

  @override
  Size get preferredSize => Size.fromHeight(
        kToolbarHeight + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: automaticallyImplyLeading,
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.heroGradient,
        ),
      ),
      title: subtitle == null
          ? Text(title)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
      actions: actions,
      bottom: bottom,
    );
  }
}

/// Kartu putih dengan aksen gradasi halus, efek hover interaktif di Web, dan bayangan biru lembut.
class ElegantCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double borderRadius;

  const ElegantCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderRadius = 18,
  });

  @override
  State<ElegantCard> createState() => _ElegantCardState();
}

class _ElegantCardState extends State<ElegantCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final activeHover = interactive && _hovered;

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: interactive ? (_) => setState(() => _hovered = true) : null,
      onExit: interactive ? (_) => setState(() => _hovered = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: AppColors.cardSurfaceGradient,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: activeHover
                ? AppColors.primaryLight.withValues(alpha: 0.55)
                : AppColors.cardBorder,
            width: activeHover ? 1.3 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBlue.withValues(
                alpha: activeHover ? 0.13 : 0.06,
              ),
              blurRadius: activeHover ? 22 : 16,
              offset: Offset(0, activeHover ? 8 : 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            hoverColor: AppColors.iceBlue.withValues(alpha: 0.35),
            child: Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
