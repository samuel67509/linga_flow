import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/saved_words.dart';
import '../services/saved_words_service.dart';
import '../services/tts_service.dart';
import '../theme/app_colors.dart';
import '../widgets/section_empty_state.dart';

/// Body for the "Saved Words" sidebar section.
/// Lists bookmarked vocabulary, lets the learner hear or remove each.
class SavedWordsView extends StatefulWidget {
  const SavedWordsView({super.key});

  @override
  State<SavedWordsView> createState() => _SavedWordsViewState();
}

class _SavedWordsViewState extends State<SavedWordsView> {
  String? _speakingKey;

  Future<void> _speak(SavedWord word) async {
    if (_speakingKey == word.key) {
      await TtsService.instance.stop();
      if (mounted) setState(() => _speakingKey = null);
      return;
    }

    setState(() => _speakingKey = word.key);
    try {
      await TtsService.instance.speak(
        text: word.vocabulary.ttsText ?? word.vocabulary.spanish,
        locale: word.vocabulary.ttsLocale ?? 'es-ES',
        speechRate: 0.45,
        pitch: 1.0,
        volume: 1.0,
      );
    } finally {
      if (mounted) setState(() => _speakingKey = null);
    }
  }

  Future<void> _remove(SavedWord word) async {
    await context.read<SavedWordsService>().remove(word);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed "${word.vocabulary.spanish}".'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1400),
          backgroundColor: AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<SavedWordsService>();
    final words = service.words;

    if (words.isEmpty) {
      return const SectionEmptyState(
        icon: Icons.bookmark_rounded,
        title: 'No saved words yet',
        message:
            'While reading lessons, tap the bookmark icon on any word '
            'to keep it here for review.',
      );
    }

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
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${words.length} word${words.length == 1 ? '' : 's'}',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () async {
                      await TtsService.instance.stop();
                      await service.clear();
                    },
                    icon: const Icon(
                      Icons.delete_sweep_rounded,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    label: const Text(
                      'Clear all',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < words.length; i++)
                      _SavedWordTile(
                        word: words[i],
                        isLast: i == words.length - 1,
                        speaking: _speakingKey == words[i].key,
                        onSpeak: () => _speak(words[i]),
                        onRemove: () => _remove(words[i]),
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

class _SavedWordTile extends StatelessWidget {
  const _SavedWordTile({
    required this.word,
    required this.isLast,
    required this.speaking,
    required this.onSpeak,
    required this.onRemove,
  });

  final SavedWord word;
  final bool isLast;
  final bool speaking;
  final VoidCallback onSpeak;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isLast ? Colors.transparent : AppColors.line,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 36,
            width: 36,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bookmark_rounded,
              color: AppColors.accent,
              size: 16,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  word.vocabulary.spanish,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  word.vocabulary.english,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'From ${word.lessonTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: speaking ? 'Stop' : 'Play pronunciation',
            child: Material(
              color: speaking
                  ? AppColors.accent
                  : AppColors.accentSoft,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onSpeak,
                child: SizedBox(
                  height: 36,
                  width: 36,
                  child: Icon(
                    speaking
                        ? Icons.stop_rounded
                        : Icons.volume_up_rounded,
                    size: 17,
                    color: speaking
                        ? Colors.white
                        : AppColors.accent,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: 'Remove',
            child: Material(
              color: AppColors.canvas,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const SizedBox(
                  height: 36,
                  width: 36,
                  child: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}