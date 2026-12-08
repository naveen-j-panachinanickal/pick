import 'package:material_ui/material_ui.dart';

import '../ai/photo_editor.dart';
import '../ai/photo_tips.dart';
import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';

/// Everything Pick suggests for one photo: a better similar shot, and edits.
class PhotoSuggestions {
  PhotoSuggestions._(
      this.tips, this.straighten, this.betterShot, this.betterReason);

  factory PhotoSuggestions.of(AnalysisResult result, PhotoAnalysis photo) {
    PhotoAnalysis? better;
    String? reason;
    if (!photo.isBestInGroup) {
      final group = result.similarTo(photo);
      if (group.isNotEmpty) {
        better = group.first;
        final flags = photo.scores.flags;
        reason = flags.contains(PhotoFlag.eyesClosed) &&
                !better.scores.flags.contains(PhotoFlag.eyesClosed)
            ? 'A similar shot has everyone\'s eyes open'
            : flags.contains(PhotoFlag.blurry) &&
                    !better.scores.flags.contains(PhotoFlag.blurry)
                ? 'A similar shot is sharper'
                : 'A similar shot scores higher';
      }
    }
    return PhotoSuggestions._(
        suggestTips(photo), suggestStraighten(photo), better, reason);
  }

  final List<PhotoTip> tips;

  /// Degrees to turn the photo to level it, or null.
  final double? straighten;
  final PhotoAnalysis? betterShot;
  final String? betterReason;

  int get count =>
      tips.length + (straighten == null ? 0 : 1) + (betterShot == null ? 0 : 1);

  /// Edits that "Create edit" would start with.
  bool get hasEdits => tips.isNotEmpty || straighten != null;
  bool get isEmpty => count == 0;
}

IconData iconFor(Adjustment a) => switch (a) {
      Adjustment.brightness => Icons.wb_sunny_outlined,
      Adjustment.contrast => Icons.contrast,
      Adjustment.highlights => Icons.wb_cloudy_outlined,
      Adjustment.shadows => Icons.nights_stay_outlined,
      Adjustment.saturation => Icons.palette_outlined,
      Adjustment.warmth => Icons.thermostat_outlined,
      Adjustment.sharpen => Icons.center_focus_strong_outlined,
    };

/// The "Make it great" list: better shot first, then edit values, then a
/// button that opens the editor with all of them applied.
class MakeItGreatCard extends StatelessWidget {
  const MakeItGreatCard({
    super.key,
    required this.suggestions,
    this.onOpenBetterShot,
    this.onCreateEdit,
  });

  final PhotoSuggestions suggestions;
  final VoidCallback? onOpenBetterShot;
  final VoidCallback? onCreateEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = suggestions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text('Make it great', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        if (s.isEmpty)
          Text('Ready to post ✓ No changes needed.',
              style: theme.textTheme.bodyMedium),
        if (s.betterShot != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.compare_outlined),
            title: Text(s.betterReason!),
            subtitle: const Text('Tap to see it'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenBetterShot,
          ),
        if (s.straighten != null)
          _TipRow(
            icon: Icons.straighten,
            label: 'Straighten',
            reason: 'Photo looks tilted',
            value: degreesLabel(s.straighten!),
          ),
        for (final t in s.tips)
          _TipRow(
            icon: iconFor(t.adjustment),
            label: t.adjustment.label,
            reason: t.reason,
            value: t.valueLabel,
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: s.hasEdits
              ? FilledButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('Create edit'),
                  onPressed: onCreateEdit,
                )
              : OutlinedButton.icon(
                  icon: const Icon(Icons.crop),
                  label: const Text('Crop or edit'),
                  onPressed: onCreateEdit,
                ),
        ),
        const SizedBox(height: 4),
        Text('Your original stays as it is. The edit is saved as a copy.',
            style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// One suggestion: icon, what and why, and the value in a chip.
class _TipRow extends StatelessWidget {
  const _TipRow({
    required this.icon,
    required this.label,
    required this.reason,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String reason;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodyLarge),
                Text(reason, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              value,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pop-up: slides up over the photo, says how many suggestions there
/// are, and slides away by itself after a few seconds.
class SuggestionBanner extends StatelessWidget {
  const SuggestionBanner({
    super.key,
    required this.visible,
    required this.count,
    required this.onTap,
  });

  final bool visible;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1.5),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: Material(
            color: theme.colorScheme.inverseSurface,
            elevation: 6,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome,
                        color: theme.colorScheme.onInverseSurface, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      count == 1
                          ? '1 way to make this better'
                          : '$count ways to make this better',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onInverseSurface),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
