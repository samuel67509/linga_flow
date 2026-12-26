import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/assessment_progress_service.dart';
import '../services/progress_service.dart';
import '../services/saved_words_service.dart';
import '../services/settings_service.dart';
import '../services/tts_service.dart';
import '../theme/app_colors.dart';

/// Body for the "Settings" sidebar section.
///
/// Sections:
///   • Audio — speech rate, pitch, locale, voice, autoplay
///   • Practice — questions per session, pass threshold
///   • Feedback — haptics
///   • Data — reset progress, clear saved words, clear assessments
class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  bool _busy = false;

  /// Device voices, loaded once per mount and refreshed on locale change.
  List<TtsVoiceOption> _voices = [];
  bool _voicesLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVoices();
    // Apply the persisted voice to the engine after the first frame
    // so what the user hears matches what Settings shows.
    WidgetsBinding.instance.addPostFrameCallback((_) => _applySavedVoice());
  }

  Future<void> _loadVoices() async {
    setState(() => _voicesLoading = true);
    final voices = await TtsService.instance.listSpanishVoices();
    if (!mounted) return;
    setState(() {
      _voices = voices;
      _voicesLoading = false;
    });
  }

  Future<void> _applySavedVoice() async {
    final settings = context.read<SettingsService>();

    if (!settings.hasExplicitVoice) {
      await TtsService.instance.clearVoice();
      return;
    }

    final match = _voices.where(
      (v) =>
          v.name == settings.voiceName &&
          v.locale == settings.voiceLocale,
    );

    if (match.isNotEmpty) {
      await TtsService.instance.setVoice(match.first);
    } else {
      // Saved voice no longer installed — reset to default.
      await TtsService.instance.clearVoice();
    }
  }

  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required String actionLabel,
    required Future<void> Function() action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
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
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$title — done.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final isMobile = MediaQuery.sizeOf(context).width < 760;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 18 : 44,
        vertical: isMobile ? 26 : 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Header(
                title: 'Settings',
                subtitle: 'Audio, practice, and your data',
              ),
              const SizedBox(height: 20),

              // ---------- AUDIO ----------
              _SectionCard(
                title: 'Audio',
                icon: Icons.volume_up_rounded,
                children: [
                  _SliderRow(
                    label: 'Speech rate',
                    value: settings.speechRate,
                    min: 0.2,
                    max: 0.6,
                    divisions: 8,
                    valueLabel: '${settings.speechRate.toStringAsFixed(2)}×',
                    onChanged: (v) => settings.setSpeechRate(v),
                  ),
                  const SizedBox(height: 8),
                  _SliderRow(
                    label: 'Pitch',
                    value: settings.pitch,
                    min: 0.7,
                    max: 1.3,
                    divisions: 6,
                    valueLabel: settings.pitch.toStringAsFixed(2),
                    onChanged: (v) => settings.setPitch(v),
                  ),
                  const SizedBox(height: 8),
                  _LocaleDropdown(
                    value: settings.ttsLocale,
                    onChanged: (v) async {
                      await settings.setTtsLocale(v);
                      // Locale change reveals a different voice set.
                      await _loadVoices();
                      await _applySavedVoice();
                    },
                  ),
                  const SizedBox(height: 8),
                  _VoiceDropdown(
                    loading: _voicesLoading,
                    voices: _voices,
                    selectedName: settings.voiceName,
                    selectedLocale: settings.voiceLocale,
                    systemLocale: settings.ttsLocale,
                    onSystemDefault: () async {
                      await settings.clearVoice();
                      await TtsService.instance.clearVoice();
                    },
                    onSelect: (voice) async {
                      await settings.setVoice(voice.name, voice.locale);
                      await TtsService.instance.setVoice(voice);
                    },
                  ),
                  const SizedBox(height: 8),
                  _SwitchRow(
                    label: 'Auto-play pronunciation',
                    description:
                        'Play the word automatically when it appears.',
                    value: settings.autoPlay,
                    onChanged: (v) => settings.setAutoPlay(v),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await TtsService.instance.speak(
                          text: 'Hola, ¿cómo estás?',
                          locale: settings.ttsLocale,
                          speechRate: settings.speechRate,
                          pitch: settings.pitch,
                          volume: 1.0,
                        );
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Preview voice'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        side: const BorderSide(color: AppColors.line),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ---------- PRACTICE ----------
              _SectionCard(
                title: 'Practice',
                icon: Icons.fitness_center_rounded,
                children: [
                  _SliderRow(
                    label: 'Questions per session',
                    value: settings.questionsPerSession.toDouble(),
                    min: 5,
                    max: 30,
                    divisions: 25,
                    valueLabel: '${settings.questionsPerSession}',
                    onChanged: (v) =>
                        settings.setQuestionsPerSession(v.round()),
                  ),
                  const SizedBox(height: 8),
                  _SliderRow(
                    label: 'Pass threshold',
                    value: settings.passThreshold,
                    min: 0.4,
                    max: 0.9,
                    divisions: 5,
                    valueLabel: '${(settings.passThreshold * 100).round()}%',
                    onChanged: (v) => settings.setPassThreshold(v),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ---------- FEEDBACK ----------
              _SectionCard(
                title: 'Feedback',
                icon: Icons.touch_app_rounded,
                children: [
                  _SwitchRow(
                    label: 'Haptic feedback',
                    description:
                        'Vibrate on correct answers and key interactions.',
                    value: settings.haptics,
                    onChanged: (v) => settings.setHaptics(v),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ---------- DATA ----------
              _SectionCard(
                title: 'Your data',
                icon: Icons.storage_rounded,
                children: [
                  _DangerButton(
                    label: 'Reset lesson progress',
                    description:
                        'Clear every completed lesson. Saved words and '
                        'assessment scores are not affected.',
                    icon: Icons.refresh_rounded,
                    onTap: _busy
                        ? null
                        : () => _confirmAndRun(
                              title: 'Reset lesson progress',
                              message:
                                  'This will un-complete every lesson. '
                                  'You can always redo them.',
                              actionLabel: 'Reset',
                              action: () async {
                                await context
                                    .read<ProgressService>()
                                    .resetAll();
                              },
                            ),
                  ),
                  const SizedBox(height: 10),
                  _DangerButton(
                    label: 'Clear saved words',
                    description:
                        'Remove every bookmarked word from your list.',
                    icon: Icons.bookmark_remove_rounded,
                    onTap: _busy
                        ? null
                        : () => _confirmAndRun(
                              title: 'Clear saved words',
                              message:
                                  'This will remove all saved words. '
                                  'This cannot be undone.',
                              actionLabel: 'Clear',
                              action: () async {
                                await context
                                    .read<SavedWordsService>()
                                    .clear();
                              },
                            ),
                  ),
                  const SizedBox(height: 10),
                  _DangerButton(
                    label: 'Clear assessment results',
                    description:
                        'Reset best scores and passed checkpoints.',
                    icon: Icons.assignment_late_rounded,
                    onTap: _busy
                        ? null
                        : () => _confirmAndRun(
                              title: 'Clear assessment results',
                              message:
                                  'This will reset every checkpoint score. '
                                  'This cannot be undone.',
                              actionLabel: 'Clear',
                              action: () async {
                                await context
                                    .read<AssessmentProgressService>()
                                    .clear();
                              },
                            ),
                  ),
                  const SizedBox(height: 10),
                  _DangerButton(
                    label: 'Reset all settings',
                    description:
                        'Restore audio, practice, and feedback defaults.',
                    icon: Icons.settings_backup_restore_rounded,
                    onTap: _busy
                        ? null
                        : () => _confirmAndRun(
                              title: 'Reset all settings',
                              message:
                                  'This will restore every preference to '
                                  'its default value.',
                              actionLabel: 'Reset',
                              action: () async {
                                await context
                                    .read<SettingsService>()
                                    .resetToDefaults();
                                await TtsService.instance.clearVoice();
                                await _loadVoices();
                              },
                            ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const _Footer(),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// PRESENTATION WIDGETS
// --------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 32,
                width: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.accent, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                valueLabel,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.accent,
            inactiveTrackColor: AppColors.accentSoft,
            thumbColor: AppColors.accent,
            overlayColor: AppColors.accent.withOpacity(0.15),
            trackHeight: 4,
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _LocaleDropdown extends StatelessWidget {
  const _LocaleDropdown({
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Voice locale',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.muted,
                size: 18,
              ),
              items: SettingsService.availableLocales
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.$1,
                      child: Text(
                        entry.$2,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Dropdown that lists the device's actual Spanish voices.
///
/// First entry is always "System default" — clears any explicit
/// selection so the engine picks based on locale. Each voice shows
/// its name, locale, and (when the platform reports it) a gender tag.
class _VoiceDropdown extends StatelessWidget {
  const _VoiceDropdown({
    required this.loading,
    required this.voices,
    required this.selectedName,
    required this.selectedLocale,
    required this.systemLocale,
    required this.onSystemDefault,
    required this.onSelect,
  });

  final bool loading;
  final List<TtsVoiceOption> voices;
  final String? selectedName;
  final String? selectedLocale;
  final String systemLocale;
  final Future<void> Function() onSystemDefault;
  final Future<void> Function(TtsVoiceOption) onSelect;

  @override
  Widget build(BuildContext context) {
    final hasExplicit =
        selectedName != null && selectedLocale != null;

    final matching = hasExplicit
        ? voices.where(
            (v) =>
                v.name == selectedName &&
                v.locale == selectedLocale,
          )
        : const Iterable<TtsVoiceOption>.empty();

    final currentId =
        matching.isEmpty ? '__system__' : matching.first.id;

    final items = <DropdownMenuItem<String>>[
      DropdownMenuItem<String>(
        value: '__system__',
        child: Text(
          'System default ($systemLocale)',
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      for (final v in voices)
        DropdownMenuItem<String>(
          value: v.id,
          child: Text(
            v.displayLabel,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Voice',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxWidth: 290),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.accent,
                    ),
                  ),
                )
              : DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: currentId,
                    isExpanded: false,
                    borderRadius: BorderRadius.circular(12),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.muted,
                      size: 18,
                    ),
                    items: items,
                    onChanged: (id) async {
                      if (id == null) return;
                      if (id == '__system__') {
                        await onSystemDefault();
                        return;
                      }
                      final match = voices.where((v) => v.id == id);
                      if (match.isEmpty) return;
                      await onSelect(match.first);
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: AppColors.accent,
        ),
      ],
    );
  }
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String description;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: Colors.red.shade50.withOpacity(
              disabled ? 0.4 : 1.0,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.red.withOpacity(
                disabled ? 0.15 : 0.30,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: Colors.red.withOpacity(
                  disabled ? 0.4 : 1.0,
                ),
                size: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.red.withOpacity(
                          disabled ? 0.5 : 1.0,
                        ),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        color: AppColors.muted.withOpacity(
                          disabled ? 0.6 : 1.0,
                        ),
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'LINGAFLOW  •  LEARN LANGUAGES. FIND YOUR FLOW.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFB0B7C3),
            fontSize: 9,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}