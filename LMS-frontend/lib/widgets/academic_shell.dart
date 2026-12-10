/*
 * FILE: academic_shell.dart
 * PURPOSE: Provides a responsive, HCI-compliant navigation shell with a
 *          collapsible desktop/tablet sidebar, mobile drawer, top bar,
 *          Light/Dark theme toggle, and sign-out action.
 * INPUT: Current `UserProfile`, navigation items, active tab index, primary
 *        action label/callback, and main body widget.
 * PROCESS: Switches between a persistent collapsible frosted-glass sidebar
 *          (`>= 840px`) and a top bar + modal `Drawer` (`< 840px`), enforcing
 *          48px+ touch targets and the 8px spacing grid.
 * OUTPUT: Renders `AcademicShell` and `AcademicNavItem`.
 */

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import 'brand_mark.dart';
import 'liquid_glass_container.dart';
import 'user_avatar.dart';

class AcademicNavItem {
  const AcademicNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class AcademicShell extends StatefulWidget {
  const AcademicShell({
    super.key,
    required this.user,
    required this.title,
    required this.subtitle,
    required this.navItems,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onLogout,
    required this.body,
    this.primaryActionLabel,
    this.primaryActionIcon,
    this.onPrimaryAction,
    this.isPrimaryActionBusy = false,
  });

  final UserProfile user;
  final String title;
  final String subtitle;
  final List<AcademicNavItem> navItems;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onLogout;
  final Widget body;
  final String? primaryActionLabel;
  final IconData? primaryActionIcon;
  final VoidCallback? onPrimaryAction;
  final bool isPrimaryActionBusy;

  @override
  State<AcademicShell> createState() => _AcademicShellState();
}

class _AcademicShellState extends State<AcademicShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isSidebarCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isDesktop = width >= 840;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: palette.canvas,
      drawer: isDesktop
          ? null
          : Drawer(
              width: 288,
              child: SafeArea(
                child: _buildSidebarContent(
                  palette: palette,
                  collapsed: false,
                  closeDrawerOnSelect: true,
                ),
              ),
            ),
      floatingActionButton: (!isDesktop && widget.onPrimaryAction != null)
          ? FloatingActionButton.extended(
              onPressed: widget.isPrimaryActionBusy
                  ? null
                  : widget.onPrimaryAction,
              icon: widget.isPrimaryActionBusy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.onAccent,
                        ),
                      ),
                    )
                  : Icon(widget.primaryActionIcon ?? Icons.add_rounded),
              label: Text(widget.primaryActionLabel ?? 'New'),
            )
          : null,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (isDesktop)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  width: _isSidebarCollapsed ? 80 : 256,
                  child: LiquidGlassContainer(
                    borderRadius: AppRadii.card,
                    child: _buildSidebarContent(
                      palette: palette,
                      collapsed: _isSidebarCollapsed,
                      closeDrawerOnSelect: false,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(palette: palette, isDesktop: isDesktop),
                  Expanded(child: widget.body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required MonochromePalette palette,
    required bool isDesktop,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 24 : 16,
        16,
        isDesktop ? 24 : 16,
        8,
      ),
      child: LiquidGlassContainer(
        borderRadius: AppRadii.card,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            if (!isDesktop) ...<Widget>[
              IconButton(
                onPressed: () {
                  _scaffoldKey.currentState?.openDrawer();
                },
                tooltip: 'Open navigation menu',
                icon: Icon(Icons.menu_rounded, color: palette.textPrimary),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (isDesktop && widget.onPrimaryAction != null) ...<Widget>[
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: widget.isPrimaryActionBusy
                    ? null
                    : widget.onPrimaryAction,
                icon: widget.isPrimaryActionBusy
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            palette.onAccent,
                          ),
                        ),
                      )
                    : Icon(
                        widget.primaryActionIcon ?? Icons.add_rounded,
                        size: 18,
                      ),
                label: Text(widget.primaryActionLabel ?? 'New'),
              ),
            ],
            const SizedBox(width: 12),
            const ThemeToggleButton(compact: true),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarContent({
    required MonochromePalette palette,
    required bool collapsed,
    required bool closeDrawerOnSelect,
  }) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: collapsed
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.spaceBetween,
            children: <Widget>[
              if (!collapsed)
                Expanded(
                  child: Row(
                    children: <Widget>[
                      const BrandMark(size: 36, showGlow: false),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'AI-LMS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              widget.user.roleLabel.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (!closeDrawerOnSelect)
                IconButton(
                  onPressed: () {
                    setState(() {
                      _isSidebarCollapsed = !_isSidebarCollapsed;
                    });
                  },
                  tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                  icon: Icon(
                    collapsed
                        ? Icons.chevron_right_rounded
                        : Icons.chevron_left_rounded,
                    color: palette.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          for (int index = 0; index < widget.navItems.length; index++) ...<Widget>[
            _SidebarNavTile(
              item: widget.navItems[index],
              isSelected: index == widget.selectedIndex,
              collapsed: collapsed,
              onTap: () {
                widget.onSelectIndex(index);
                if (closeDrawerOnSelect) {
                  Navigator.of(context).pop();
                }
              },
            ),
            const SizedBox(height: 8),
          ],
          const Spacer(),
          const Divider(),
          const SizedBox(height: 12),
          if (!collapsed) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: <Widget>[
                  UserAvatar(user: widget.user, size: 38, showRing: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          widget.user.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          widget.user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          AnimatedBuilder(
            animation: ThemeController.instance,
            builder: (BuildContext context, Widget? child) {
              final bool isDark = ThemeController.instance.isDark;
              return _SidebarActionTile(
                icon: isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                label: isDark ? 'Light mode' : 'Dark mode',
                collapsed: collapsed,
                onTap: () {
                  ThemeController.instance.toggle();
                },
              );
            },
          ),
          const SizedBox(height: 8),
          _SidebarActionTile(
            icon: Icons.logout_rounded,
            label: 'Sign out',
            collapsed: collapsed,
            onTap: () {
              if (closeDrawerOnSelect) {
                Navigator.of(context).pop();
              }
              widget.onLogout();
            },
          ),
        ],
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.item,
    required this.isSelected,
    required this.collapsed,
    required this.onTap,
  });

  final AcademicNavItem item;
  final bool isSelected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color background = isSelected ? palette.accent : Colors.transparent;
    final Color foreground = isSelected
        ? palette.onAccent
        : palette.textSecondary;

    return Tooltip(
      message: collapsed ? item.label : '',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.button),
          child: Container(
            height: 48,
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(
                color: isSelected ? palette.accent : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: <Widget>[
                Icon(
                  isSelected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: foreground,
                ),
                if (!collapsed) ...<Widget>[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarActionTile extends StatelessWidget {
  const _SidebarActionTile({
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Tooltip(
      message: collapsed ? label : '',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: Container(
          height: 48,
          padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 19, color: palette.textPrimary),
              if (!collapsed) ...<Widget>[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
