import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/assessment_progress_service.dart';
import '../services/auth_service.dart';
import '../services/progress_service.dart';
import '../services/saved_words_service.dart';
import '../services/settings_service.dart';
import '../theme/app_colors.dart';

/// Compact profile popup shown over the Home screen.
///
/// Call [UserProfile.show] to open it — it uses [showDialog] so it
/// floats above the current route and dismisses on tap-outside or
/// the close button. Not a route, so the navigation stack is untouched.
class UserProfile extends StatelessWidget {
  const UserProfile({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.35),
      builder: (_) => const UserProfile(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final progress = context.watch<ProgressService>();
    final saved = context.watch<SavedWordsService>();
    final assessments = context.watch<AssessmentProgressService>();
    final settings = context.watch<SettingsService>();

    final isMobile = MediaQuery.sizeOf(context).width < 520;
    final displayName = auth.displayName ?? 'Learner';
    final initial = displayName.isNotEmpty
        ? displayName[0].toUpperCase()
        : 'L';

    final completedLessons = progress.completed.length;
    final savedWords = saved.count;

    final passedLevels = ['A1', 'A2', 'B1', 'B2', 'C1']
        .where((l) => assessments.isPassed(l))
        .length;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 20 : 40,
        vertical: 40,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppColors.radius),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(
                context,
                displayName: displayName,
                initial: initial,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatsRow(
                      completedLessons: completedLessons,
                      savedWords: savedWords,
                      passedLevels: passedLevels,
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      icon: Icons.volume_up_rounded,
                      label: 'Voice',
                      value: settings.ttsLocaleLabel,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoRow(
                      icon: Icons.bolt_rounded,
                      label: 'Speech rate',
                      value:
                          '${settings.speechRate.toStringAsFixed(2)}×',
                    ),
                    const SizedBox(height: 18),
                    _buildSignOutButton(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required String displayName,
    required String initial,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.accent, AppColors.violet, AppColors.pink],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -60,
            right: -50,
            child: Container(
              height: 160,
              width: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 44,
                    width: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        height: 34,
                        width: 34,
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Spanish learner',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow({
    required int completedLessons,
    required int savedWords,
    required int passedLevels,
  }) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.check_circle_rounded,
            label: 'Lessons',
            value: '$completedLessons',
            color: AppColors.mint,
            bg: AppColors.mintSoft,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            icon: Icons.bookmark_rounded,
            label: 'Saved',
            value: '$savedWords',
            color: AppColors.accent,
            bg: AppColors.accentSoft,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            icon: Icons.emoji_events_rounded,
            label: 'Levels',
            value: '$passedLevels',
            color: AppColors.amber,
            bg: AppColors.amberSoft,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildSignOutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: Material(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: const Text(
                  'Sign out?',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: const Text(
                  'You can sign back in anytime. Your progress stays saved.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            );

            if (confirmed != true) return;
            if (!context.mounted) return;

            await context.read<AuthService>().signOut();
            if (!context.mounted) return;
            Navigator.of(context).pop();
          },
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.logout_rounded,
                size: 16,
                color: AppColors.danger,
              ),
              SizedBox(width: 8),
              Text(
                'Sign out',
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.85),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}