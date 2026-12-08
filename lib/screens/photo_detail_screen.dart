import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../ai/people_grouper.dart';
import '../ai/pipeline.dart';
import '../ai/share.dart';
import '../models/photo_analysis.dart';
import '../services/wallpaper.dart';
import '../widgets/make_it_great.dart';
import '../widgets/photo_tile.dart';
import 'edit_screen.dart';
import 'person_screen.dart';

/// Photo view for a list of photos: swipe left/right to browse, like the
/// gallery. Each page shows the big photo, the score breakdown ("why this
/// rank") and the similar shots it beat.
class PhotoDetailScreen extends StatefulWidget {
  const PhotoDetailScreen({
    super.key,
    required this.result,
    required this.photos,
    required this.initialIndex,
    required this.useCase,
    this.showRanks = false,
    this.people,
  });

  final AnalysisResult result;

  /// The photos to browse, in the order they appear in the grid.
  final List<PhotoAnalysis> photos;
  final int initialIndex;
  final UseCase useCase;

  /// Show "#rank" in the title (ranked tabs) rather than plain position.
  final bool showRanks;

  /// People found in the photos, for the face badges (null until found).
  final PeopleResult? people;

  @override
  State<PhotoDetailScreen> createState() => _PhotoDetailScreenState();
}

class _PhotoDetailScreenState extends State<PhotoDetailScreen> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  // The "N ways to make this better" pop-up: slides in when a photo that can
  // be improved is shown, slides away by itself after a few seconds.
  bool _bannerVisible = false;
  int _bannerCount = 0;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showBanner());
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  PhotoSuggestions _suggestionsFor(PhotoAnalysis p) =>
      PhotoSuggestions.of(widget.result, p);

  void _showBanner() {
    if (!mounted) return;
    _bannerTimer?.cancel();
    final count = _suggestionsFor(widget.photos[_index]).count;
    setState(() {
      _bannerCount = count;
      _bannerVisible = count > 0;
    });
    if (count > 0) {
      _bannerTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _bannerVisible = false);
      });
    }
  }

  void _openBetterShot(PhotoAnalysis better) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PhotoDetailScreen(
        result: widget.result,
        photos: [better, ...widget.result.similarTo(better)],
        initialIndex: 0,
        useCase: widget.useCase,
        people: widget.people,
      ),
    ));
  }

  void _createEdit(PhotoAnalysis photo, PhotoSuggestions s) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EditScreen(
        asset: widget.result.assets[photo.id]!,
        tips: s.tips,
        straighten: s.straighten,
        faces: faceAreasOf(photo, widget.result.assets[photo.id]!),
      ),
    ));
  }

  Future<void> _share(PhotoAnalysis photo) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await shareOriginal(widget.result.assets[photo.id]!);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Couldn\'t share: $e')));
    }
  }

  Future<void> _setWallpaper(PhotoAnalysis photo) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await setAsWallpaper(widget.result.assets[photo.id]!);
    } catch (e) {
      messenger.showSnackBar(const SnackBar(
          content: Text('This phone has no app for setting wallpapers.')));
    }
  }

  void _openSuggestions() {
    _bannerTimer?.cancel();
    setState(() => _bannerVisible = false);
    final photo = widget.photos[_index];
    final s = _suggestionsFor(photo);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: MakeItGreatCard(
            suggestions: s,
            onOpenBetterShot: () {
              Navigator.of(sheet).pop();
              _openBetterShot(s.betterShot!);
            },
            onCreateEdit: () {
              Navigator.of(sheet).pop();
              _createEdit(photo, s);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    final score = (photo.scores.forUseCase(widget.useCase) * 100).round();
    final position = widget.showRanks
        ? '#${_index + 1}'
        : '${_index + 1} / ${widget.photos.length}';

    return Scaffold(
      appBar: AppBar(
        title: Text('$position · ${widget.useCase.label} score $score'),
        actions: [
          IconButton(
            tooltip: 'Set as wallpaper',
            icon: const Icon(Icons.wallpaper),
            onPressed: () => _setWallpaper(photo),
          ),
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _share(photo),
          ),
        ],
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              _showBanner();
            },
            itemBuilder: (context, i) {
              final p = widget.photos[i];
              final s = _suggestionsFor(p);
              return _PhotoPage(
                result: widget.result,
                photo: p,
                useCase: widget.useCase,
                people: widget.people,
                onPeopleChanged: () => setState(() {}),
                suggestions: s,
                onOpenBetterShot:
                    s.betterShot == null ? null : () => _openBetterShot(s.betterShot!),
                onCreateEdit: () => _createEdit(p, s),
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: Center(
              child: SuggestionBanner(
                visible: _bannerVisible,
                count: _bannerCount,
                onTap: _openSuggestions,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({
    required this.result,
    required this.photo,
    required this.useCase,
    this.people,
    this.onPeopleChanged,
    required this.suggestions,
    this.onOpenBetterShot,
    this.onCreateEdit,
  });

  final AnalysisResult result;
  final PhotoAnalysis photo;
  final UseCase useCase;
  final PeopleResult? people;
  final VoidCallback? onPeopleChanged;
  final PhotoSuggestions suggestions;
  final VoidCallback? onOpenBetterShot;
  final VoidCallback? onCreateEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asset = result.assets[photo.id]!;
    final s = photo.scores;
    final similar = result.similarTo(photo);

    return ListView(
      children: [
        AspectRatio(
          aspectRatio: photo.width / (photo.height == 0 ? 1 : photo.height),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image(
                image: AssetEntityImageProvider(
                  asset,
                  isOriginal: false,
                  thumbnailSize: const ThumbnailSize.square(1600),
                ),
                fit: BoxFit.contain,
              ),
              if (people != null)
                Positioned(
                  right: 8,
                  top: 8,
                  child: _FaceBadges(
                    result: result,
                    people: people!,
                    inPhoto: people!.peopleIn(photo.id),
                    useCase: useCase,
                    onChanged: onPeopleChanged,
                  ),
                ),
            ],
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
              MakeItGreatCard(
                suggestions: suggestions,
                onOpenBetterShot: onOpenBetterShot,
                onCreateEdit: onCreateEdit,
              ),
              const Divider(height: 32),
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
                    // Opens the similar shots on their own, so swiping there
                    // compares them side by side.
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PhotoDetailScreen(
                          result: result,
                          photos: similar,
                          initialIndex: i,
                          useCase: useCase,
                          people: people,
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
    );
  }
}

/// Small round faces in the photo's corner, one per person in it. Tap one to
/// see more photos of that person.
class _FaceBadges extends StatelessWidget {
  const _FaceBadges({
    required this.result,
    required this.people,
    required this.inPhoto,
    required this.useCase,
    this.onChanged,
  });

  final AnalysisResult result;
  final PeopleResult people;
  final List<Person> inPhoto;
  final UseCase useCase;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    if (inPhoto.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final person in inPhoto)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Tooltip(
              message: person.label,
              child: GestureDetector(
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(
                      builder: (_) => PersonScreen(
                        result: result,
                        people: people,
                        person: person,
                        useCase: useCase,
                      ),
                    ))
                    .then((_) => onChanged?.call()),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(blurRadius: 4, color: Colors.black38)],
                  ),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundImage: person.bestFace.avatar == null
                        ? null
                        : MemoryImage(person.bestFace.avatar!),
                  ),
                ),
              ),
            ),
          ),
      ],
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
