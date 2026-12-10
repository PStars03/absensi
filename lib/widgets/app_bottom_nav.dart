import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class _NavItemMeta {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItemMeta({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Taskbar / Dock Navigation Bar adaptif (Web Desktop Floating Dock & Mobile Bar).
/// Tab `Ujian` tetap tepat di samping `Dashboard` untuk Super Admin dan Siswa.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final String role; // 'student', 'teacher', 'admin'
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.role,
    required this.onTap,
  });

  static void handleTap(
    BuildContext context, {
    required String role,
    required int index,
    required int currentIndex,
  }) {
    if (index == currentIndex) return;
    if (role == 'admin') {
      switch (index) {
        case 0:
          Navigator.pushReplacementNamed(context, '/admin-dashboard');
          break;
        case 1:
          Navigator.pushReplacementNamed(context, '/admin-exams');
          break;
        case 2:
          Navigator.pushReplacementNamed(context, '/homework');
          break;
        case 3:
          Navigator.pushNamed(context, '/admin-users');
          break;
        case 4:
          Navigator.pushNamed(context, '/admin-schedule');
          break;
        case 5:
          Navigator.pushNamed(context, '/profile');
          break;
      }
      return;
    }

    if (role == 'teacher') {
      switch (index) {
        case 0:
          Navigator.pushReplacementNamed(context, '/teacher-dashboard');
          break;
        case 1:
          Navigator.pushReplacementNamed(context, '/teacher-schedule');
          break;
        case 2:
          Navigator.pushReplacementNamed(context, '/homework');
          break;
        case 3:
          Navigator.pushNamed(context, '/profile');
          break;
      }
      return;
    }

    // student
    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, '/student-dashboard');
        break;
      case 1:
        Navigator.pushReplacementNamed(context, '/student-exams');
        break;
      case 2:
        Navigator.pushReplacementNamed(context, '/student-schedule');
        break;
      case 3:
        Navigator.pushReplacementNamed(context, '/homework');
        break;
      case 4:
        Navigator.pushNamed(context, '/profile');
        break;
    }
  }

  List<_NavItemMeta> get _items {
    switch (role) {
      case 'teacher':
        return const [
          _NavItemMeta(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            label: 'Dashboard',
          ),
          _NavItemMeta(
            icon: Icons.schedule_outlined,
            activeIcon: Icons.schedule_rounded,
            label: 'Jadwal',
          ),
          _NavItemMeta(
            icon: Icons.assignment_outlined,
            activeIcon: Icons.assignment_rounded,
            label: 'Tugas/PR',
          ),
          _NavItemMeta(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
      case 'admin':
        return const [
          _NavItemMeta(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            label: 'Dashboard',
          ),
          _NavItemMeta(
            icon: Icons.shield_outlined,
            activeIcon: Icons.shield_rounded,
            label: 'Ujian',
          ),
          _NavItemMeta(
            icon: Icons.assignment_outlined,
            activeIcon: Icons.assignment_rounded,
            label: 'Tugas/PR',
          ),
          _NavItemMeta(
            icon: Icons.people_outline_rounded,
            activeIcon: Icons.people_rounded,
            label: 'Pengguna',
          ),
          _NavItemMeta(
            icon: Icons.schedule_outlined,
            activeIcon: Icons.schedule_rounded,
            label: 'Jadwal',
          ),
          _NavItemMeta(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
      default: // student
        return const [
          _NavItemMeta(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            label: 'Dashboard',
          ),
          _NavItemMeta(
            icon: Icons.shield_outlined,
            activeIcon: Icons.shield_rounded,
            label: 'Ujian',
          ),
          _NavItemMeta(
            icon: Icons.schedule_outlined,
            activeIcon: Icons.schedule_rounded,
            label: 'Jadwal',
          ),
          _NavItemMeta(
            icon: Icons.assignment_outlined,
            activeIcon: Icons.assignment_rounded,
            label: 'Tugas/PR',
          ),
          _NavItemMeta(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final width = MediaQuery.sizeOf(context).width;
    final isWebDock = width >= 680;

    if (isWebDock) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
        child: Center(
          heightFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFFFFF), Color(0xFFF6FAFF)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.cardBorder, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBlue.withValues(alpha: 0.14),
                  blurRadius: 26,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: AppColors.primaryLight.withValues(alpha: 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < items.length; i++) ...[
                    _WebDockItem(
                      meta: items[i],
                      isSelected: i == currentIndex,
                      onTap: () => onTap(i),
                    ),
                    if (i < items.length - 1) const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Mobile compact pill bar
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: i == currentIndex
                                  ? AppColors.iceBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              i == currentIndex
                                  ? items[i].activeIcon
                                  : items[i].icon,
                              size: 21,
                              color: i == currentIndex
                                  ? AppColors.primaryBlue
                                  : AppColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 10.5,
                              fontWeight: i == currentIndex
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: i == currentIndex
                                  ? AppColors.primaryBlue
                                  : AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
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

class _WebDockItem extends StatefulWidget {
  final _NavItemMeta meta;
  final bool isSelected;
  final VoidCallback onTap;

  const _WebDockItem({
    required this.meta,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_WebDockItem> createState() => _WebDockItemState();
}

class _WebDockItemState extends State<_WebDockItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.isSelected;
    final fg = selected
        ? Colors.white
        : (_hovered ? AppColors.primaryBlue : AppColors.textSecondary);

    return Tooltip(
      message: widget.meta.label,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 16 : 13,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.primaryGradient : null,
              color: selected
                  ? null
                  : (_hovered ? AppColors.iceBlue : Colors.transparent),
              borderRadius: BorderRadius.circular(20),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.primaryBlue.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? widget.meta.activeIcon : widget.meta.icon,
                  size: 20,
                  color: fg,
                ),
                const SizedBox(width: 7),
                Text(
                  widget.meta.label,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
