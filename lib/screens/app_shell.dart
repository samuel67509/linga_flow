import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:linga_flow/models/sidebar_items.dart';
import 'package:linga_flow/theme/app_colors.dart';
import 'package:linga_flow/widgets/user_profile.dart';
import 'package:provider/provider.dart';

import '../services/progress_service.dart';

/// Persistent chrome (sidebar + topbar) shared by all section routes.
/// The active route's widget is passed in as [child].
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  bool _sidebarExpanded = true;

  late final AnimationController _pulseController;
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  String get _currentPath => GoRouterState.of(context).matchedLocation;

  void _go(SidebarItem item) {
    HapticFeedback.selectionClick();
    if (_currentPath != item.path) {
      context.go(item.path);
    }
  }

  void _closeDrawer(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------
  @override
  Widget build(BuildContext context) {
    context.watch<ProgressService>();

    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 760;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      drawer: isMobile
          ? Drawer(
              width: 272,
              backgroundColor: AppColors.surface,
              child: SafeArea(
                child: _buildSidebar(expanded: true, isDrawer: true),
              ),
            )
          : null,
      body: SafeArea(
        child: Row(
          children: [
            if (!isMobile) _buildDesktopSidebar(),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(isMobile: isMobile),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SIDEBAR
  // --------------------------------------------------
  Widget _buildDesktopSidebar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: _sidebarExpanded ? 236 : 76,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.line)),
      ),
      child: _buildSidebar(expanded: _sidebarExpanded),
    );
  }

  Widget _buildSidebar({required bool expanded, bool isDrawer = false}) {
    final active = _currentPath;

    return Column(
      children: [
        SizedBox(
          height: 76,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showBrand = expanded && constraints.maxWidth > 120;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: showBrand ? 20 : 0),
                child: Row(
                  mainAxisAlignment: showBrand
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 34,
                      width: 34,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.accent,
                            AppColors.violet,
                            AppColors.pink,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withOpacity(0.4),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    if (showBrand) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: ShimmerText(
                          text: 'lingaflow',
                          controller: _shimmerController,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),

        if (!isDrawer)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Align(
              alignment: expanded ? Alignment.centerRight : Alignment.center,
              child: IconButton(
                tooltip: expanded ? 'Collapse sidebar' : 'Expand sidebar',
                onPressed: () =>
                    setState(() => _sidebarExpanded = !_sidebarExpanded),
                icon: Icon(
                  expanded
                      ? Icons.keyboard_double_arrow_left_rounded
                      : Icons.keyboard_double_arrow_right_rounded,
                  color: AppColors.muted,
                  size: 20,
                ),
              ),
            ),
          ),

        if (isDrawer) const SizedBox(height: 8),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final item in SidebarItems.primary)
                _navItem(
                  item: item,
                  expanded: expanded,
                  selected: active == item.path,
                  onTap: () {
                    _closeDrawer(context);
                    _go(item);
                  },
                ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: Column(
            children: [
              const Divider(color: AppColors.line, height: 1),
              const SizedBox(height: 8),
              for (final item in SidebarItems.footer)
                _navItem(
                  item: item,
                  expanded: expanded,
                  selected: active == item.path,
                  onTap: () {
                    _closeDrawer(context);
                    _go(item);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _navItem({
    required SidebarItem item,
    required bool expanded,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showLabel = expanded && constraints.maxWidth > 80;
          return Tooltip(
            message: showLabel ? '' : item.label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 44,
                  padding: EdgeInsets.symmetric(horizontal: showLabel ? 12 : 0),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: showLabel
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      Icon(
                        item.icon,
                        size: 19,
                        color: selected ? AppColors.accent : AppColors.inkSoft,
                      ),
                      if (showLabel) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected ? AppColors.accent : AppColors.ink,
                            ),
                          ),
                        ),
                        if (selected)
                          Container(
                            height: 6,
                            width: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // TOP BAR
  // --------------------------------------------------
  Widget _buildTopBar({required bool isMobile}) {
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 32),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.86),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (isMobile) ...[
            Builder(
              builder: (context) => IconButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded, color: AppColors.ink),
              ),
            ),
            const SizedBox(width: 4),
          ],

          _buildStreakPill(),

          const Spacer(),

          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () => UserProfile.show(context),
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 30,
                      width: 30,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.accent,
                            AppColors.violet,
                            AppColors.pink,
                          ],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 9),
                      const Text(
                        'Learner',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.muted,
                        size: 17,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox(
            height: 12,
            width: 12,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, __) {
                    final t = _pulseController.value;
                    return Container(
                      height: 6 + 10 * t,
                      width: 6 + 10 * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.amber.withOpacity(0.35 * (1 - t)),
                      ),
                    );
                  },
                ),
                Container(
                  height: 6,
                  width: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.amber,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            '7-day streak',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.amber,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// SHIMMER TEXT
// --------------------------------------------------
class ShimmerText extends StatelessWidget {
  const ShimmerText({super.key, required this.text, required this.controller});

  final String text;
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final t = controller.value;
        final shift = (t * 2) - 1;
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-1 + shift, 0),
            end: Alignment(1 + shift, 0),
            colors: const [
              AppColors.ink,
              AppColors.accent,
              AppColors.pink,
              AppColors.accent,
              AppColors.ink,
            ],
            stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
          ).createShader(bounds),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18,
              letterSpacing: -0.6,
            ),
          ),
        );
      },
    );
  }
}