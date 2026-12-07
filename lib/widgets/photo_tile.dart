import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

/// Square grid tile showing a photo with a score badge.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.asset,
    required this.score,
    this.rank,
    this.dimmed = false,
    this.onTap,
  });

  final AssetEntity asset;
  final double score;
  final int? rank;
  final bool dimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: dimmed ? 0.45 : 1,
            child: Image(
              image: AssetEntityImageProvider(
                asset,
                isOriginal: false,
                thumbnailSize: const ThumbnailSize.square(300),
              ),
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          if (rank != null)
            Positioned(
              left: 4,
              top: 4,
              child: _Badge(
                text: '#$rank',
                color: scheme.primary,
                textColor: scheme.onPrimary,
              ),
            ),
          Positioned(
            right: 4,
            bottom: 4,
            child: _Badge(
              text: (score * 100).round().toString(),
              color: Colors.black54,
              textColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.color,
    required this.textColor,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
