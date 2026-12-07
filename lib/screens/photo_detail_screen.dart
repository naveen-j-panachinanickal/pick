import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';
import '../widgets/photo_tile.dart';

/// Big photo, score breakdown ("why this rank") and the similar shots it beat.
class PhotoDetailScreen extends StatelessWidget {
  const PhotoDetailScreen({
    super.key,
    required this.result,
    required this.photo,
    required this.useCase,
  });

  final AnalysisResult result;
  final PhotoAnalysis photo;
  final UseCase useCase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asset = result.assets[photo.id]!;
    final s = photo.scores;
    final similar = result.similarTo(photo);

    return Scaffold(
      appBar: AppBar(
        title: Text('${useCase.label} score ${(s.forUseCase(useCase) * 100).round()}'),
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: photo.width / (photo.height == 0 ? 1 : photo.height),
            child: Image(
              image: AssetEntityImageProvider(
                asset,
                isOriginal: false,
                thumbnailSize: const ThumbnailSize.square(1600),
              ),
              fit: BoxFit.contain,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.flags.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final f in s.flags)
                        Chip(
                          avatar: const Icon(Icons.warning_amber, size: 18),
                          label: Text(f.label),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (!photo.isBestInGroup) ...[
                  Text('A better similar shot exists in this group.',
                      style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                ],
                Text('Why this score', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                _ScoreBar('Sharpness', s.sharpness),
                _ScoreBar('Lighting / exposure', s.exposure),
                _ScoreBar('Contrast', s.contrast),
                _ScoreBar('Colour', s.colorful),
                if (s.faces != null)
                  _ScoreBar(
                      'Faces (${photo.faces.count}) · eyes open, smiles',
                      s.faces!),
                const Divider(height: 32),
                _ScoreBar('Overall', s.overall),
                for (final u in UseCase.values.where((u) => u != UseCase.best))
                  _ScoreBar(u.label, s.forUseCase(u)),
                const SizedBox(height: 8),
                Text(
                  '${photo.width} × ${photo.height} · '
                  '${photo.megapixels.toStringAsFixed(1)} MP',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (similar.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Similar shots (${similar.length})',
                  style: theme.textTheme.titleMedium),
            ),
            SizedBox(
              height: 110,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: similar.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final p = similar[i];
                  return SizedBox(
                    width: 110,
                    child: PhotoTile(
                      asset: result.assets[p.id]!,
                      score: p.scores.overall,
                      onTap: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => PhotoDetailScreen(
                            result: result,
                            photo: p,
                            useCase: useCase,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar(this.label, this.value);

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(label)),
          Expanded(
            flex: 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              (value * 100).round().toString(),
              textAlign: TextAlign.right,
              style: theme.textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
