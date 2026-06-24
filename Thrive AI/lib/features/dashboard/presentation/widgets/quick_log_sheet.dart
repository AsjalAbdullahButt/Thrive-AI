import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';

/// A selectable mood option for the quick-log sheet and dashboard mood tag.
class MoodOption {
  const MoodOption({required this.emoji, required this.label});

  final String emoji;
  final String label;
}

/// The fixed set of moods a user can log.
const List<MoodOption> moodOptions = [
  MoodOption(emoji: '😄', label: 'Great'),
  MoodOption(emoji: '🙂', label: 'Good'),
  MoodOption(emoji: '😌', label: 'Calm'),
  MoodOption(emoji: '😐', label: 'Okay'),
  MoodOption(emoji: '😟', label: 'Low'),
  MoodOption(emoji: '😣', label: 'Stressed'),
];

/// Bottom sheet for logging the current mood. Returns the selected
/// [MoodOption] (or null if dismissed) via [show].
class QuickLogSheet extends StatefulWidget {
  const QuickLogSheet({super.key});

  static Future<MoodOption?> show(BuildContext context) {
    return showModalBottomSheet<MoodOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const QuickLogSheet(),
    );
  }

  @override
  State<QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<QuickLogSheet> {
  MoodOption? _selected;
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('How are you feeling?', style: AppTypography.title),
                const SizedBox(height: 4),
                Text(
                  'Log your mood to track your wellness.',
                  style: AppTypography.body,
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final mood in moodOptions)
                      _MoodChip(
                        mood: mood,
                        selected: _selected?.label == mood.label,
                        onTap: () => setState(() => _selected = mood),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                AppTextField(
                  controller: _noteController,
                  label: 'Note (optional)',
                  hint: "What's on your mind?",
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Save',
                  onPressed: _selected == null
                      ? null
                      : () => Navigator.pop(context, _selected),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final MoodOption mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 92,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.tealLight : AppColors.bodyBg,
          borderRadius: AppRadii.smallRadius,
          border: Border.all(
            color: selected ? AppColors.teal : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(mood.emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(height: 6),
            Text(
              mood.label,
              style: AppTypography.caption.copyWith(
                color: selected ? AppColors.tealDark : AppColors.textSub,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
