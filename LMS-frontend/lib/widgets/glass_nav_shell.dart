/*
 * FILE: glass_nav_shell.dart
 * PURPOSE: Provides the shared Monochrome Liquid Glass navigation shell used by
 *          the student and teacher dashboards.
 * INPUT: Current `UserProfile`, nav items, selected index, breadcrumb/title,
 *        optional instructor badge, optional header actions, logout callback,
 *        and the page body widget.
 * PROCESS: Paints the `MonochromeCampusBackdrop`, then lays out a persistent
 *          frosted sidebar on desktop (>= 1024px) or a frosted modal drawer on
 *          mobile/tablet. A frosted top bar carries the breadcrumb, role badge,
 *          header actions, and the light/dark theme toggle.
 * OUTPUT: Renders `GlassNavShell` and `GlassNavItem`.
 */

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import 'brand_mark.dart';
import 'liquid_glass_container.dart';
import 'monochrome_campus_backdrop.dart';
import 'reactive_glass_tap.dart';
import 'user_avatar.dart';

class GlassNavItem {
  const GlassNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class GlassNavShell extends StatefulWidget {
  const GlassNavShell({
    super.key,
    required this.user,
    required this.title,
    required this.navItems,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onLogout,
    required this.body,
    this.breadcrumb,
    this.roleBadge,
    this.headerActions = const <Widget>[],
    this.navBadges = const <int, int>{},
  });

  final UserProfile user;
  final String title;
  final List<GlassNavItem> navItems;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onLogout;
  final Widget body;
  final String? breadcrumb;
  final String? roleBadge;
  final List<Widget> headerActions;
  final Map<int, int> navBadges;

  @override
  State<GlassNavShell> createState() => _GlassNavShellState();
}

class _GlassNavShellState extends State<GlassNavShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool isDesktop = width >= 1024;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.paletteOf(context).canvas,
      drawerScrimColor: AppColors.black.withValues(alpha: 0.55),
      drawer: isDesktop
          ? null
          : Drawer(
              width: 288,
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: LiquidGlassContainer(
                    borderRadius: AppRadii.card,
                    padding: const EdgeInsets.all(12),
                    child: _buildSidebar(closeDrawerOnSelect: true),
                  ),
                ),
              ),
            ),
      body: MonochromeCampusBackdrop(
        child: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (isDesktop)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                  child: SizedBox(
                    width: 256,
                    child: LiquidGlassContainer(
                      borderRadius: AppRadii.card,
                      padding: const EdgeInsets.all(12),
                      child: _buildSidebar(closeDrawerOnSelect: false),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildTopBar(isDesktop: isDesktop),
                    Expanded(child: widget.body),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({required bool isDesktop}) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 24 : 12,
        12,
        isDesktop ? 24 : 12,
        6,
      ),
      child: LiquidGlassContainer(
        borderRadius: AppRadii.card,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (widget.breadcrumb != null &&
                      widget.breadcrumb!.trim().isNotEmpty)
                    Text(
                      widget.breadcrumb!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        color: palette.textMuted,
                      ),
                    ),
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
            if (widget.roleBadge != null) ...<Widget>[
              const SizedBox(width: 8),
              _RoleBadge(label: widget.roleBadge!),
            ],
            ...widget.headerActions,
            const SizedBox(width: 8),
            const ThemeToggleButton(compact: true),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar({required bool closeDrawerOnSelect}) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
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
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 10),
        for (int index = 0; index < widget.navItems.length; index = index + 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _SidebarNavTile(
              item: widget.navItems[index],
              isSelected: index == widget.selectedIndex,
              badgeCount: widget.navBadges[index] ?? 0,
              onTap: () {
                widget.onSelectIndex(index);
                if (closeDrawerOnSelect) {
                  Navigator.of(context).pop();
                }
              },
            ),
          ),
        const Spacer(),
        const Divider(),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: <Widget>[
              UserAvatar(user: widget.user, size: 36, showRing: false),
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
        _SidebarActionTile(
          icon: Icons.logout_rounded,
          label: 'Sign out',
          onTap: () {
            if (closeDrawerOnSelect) {
              Navigator.of(context).pop();
            }
            widget.onLogout();
          },
        ),
      ],
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.subtleFill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.verified_rounded,
            size: 13,
            color: palette.textPrimary,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: palette.textPrimary,
            ),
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
    required this.badgeCount,
    required this.onTap,
  });

  final GlassNavItem item;
  final bool isSelected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color foreground = isSelected
        ? palette.onAccent
        : palette.textSecondary;

    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      baseColor: isSelected ? palette.accent : Colors.transparent,
      borderColor: isSelected ? palette.accent : Colors.transparent,
      showBorder: true,
      semanticLabel: item.label,
      child: SizedBox(
        height: 48,
        child: Row(
          children: <Widget>[
            const SizedBox(width: 12),
            Icon(
              isSelected ? item.selectedIcon : item.icon,
              size: 20,
              color: foreground,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: foreground,
                ),
              ),
            ),
            if (badgeCount > 0) ...<Widget>[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? palette.onAccent : palette.accent,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? palette.accent : palette.onAccent,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class _SidebarActionTile extends StatelessWidget {
  const _SidebarActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return ReactiveGlassTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.button),
      showBorder: true,
      semanticLabel: label,
      child: SizedBox(
        height: 48,
        child: Row(
          children: <Widget>[
            const SizedBox(width: 12),
            Icon(icon, size: 19, color: palette.textPrimary),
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
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
