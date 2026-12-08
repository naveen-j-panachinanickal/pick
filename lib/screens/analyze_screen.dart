import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';
import '../services/trip_history.dart';
import 'results_screen.dart';

/// Which trip is being analysed, so it can be kept in the trip list.
typedef TripChoice = ({
  String albumId,
  String albumName,
  DateTime from,
  DateTime to,
});

/// How many of the best photos so far are shown while analysing.
const int _kBestSoFarSlots = kBestSoFar;

/// Runs the analysis pipeline and shows progress.
class AnalyzeScreen extends StatefulWidget {
  const AnalyzeScreen({super.key, required this.assets, this.trip});

  final List<AssetEntity> assets;

  /// Kept in the trip list when the analysis finishes; null keeps nothing.
  final TripChoice? trip;

  @override
  State<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends State<AnalyzeScreen> {
  final _pipeline = AnalysisPipeline();
  PipelineProgress _progress = const PipelineProgress(0, 0);
  Uint8List? _preview;
  final _stopwatch = Stopwatch();
  late final _assetsById = {for (final a in widget.assets) a.id: a};

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    _stopwatch.start();
    final result = await _pipeline.run(
      widget.assets,
      onProgress: (p) {
        if (!mounted) return;
        setState(() {
          _progress = p;
          if (p.lastThumbnail != null) _preview = p.lastThumbnail;
        });
      },
    );
    _stopwatch.stop();
    // Not mounted = the user left before the end: keep no half-done trip.
    if (!mounted) return;
    await _keepTrip(result);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
          builder: (_) => ResultsScreen(
              result: result, tripName: widget.trip?.albumName)),
    );
  }

  Future<void> _keepTrip(AnalysisResult result) async {
    final trip = widget.trip;
    if (trip == null || result.photos.isEmpty) return;
    try {
      final history = TripHistory(await privateFile(kTripHistoryFileName));
      await history.load();
      final best = result.ranked(UseCase.best);
      history.add(Trip(
        albumId: trip.albumId,
        albumName: trip.albumName,
        from: trip.from,
        to: trip.to,
        analysedAt: DateTime.now(),
        photoIds: [for (final p in result.photos) p.id],
        coverId: best.isEmpty ? result.photos.first.id : best.first.id,
      ));
      await history.save();
    } catch (e) {
      debugPrint('Pick: could not save the trip list: $e');
    }
  }

  @override
  void dispose() {
    _pipeline.cancel();
    super.dispose();
  }

  String get _eta {
    if (_progress.done < 3) return 'Estimating time…';
    final perPhoto = _stopwatch.elapsedMilliseconds / _progress.done;
    final left = Duration(
        milliseconds: (perPhoto * (_progress.total - _progress.done)).round());
    if (left.inMinutes >= 1) return 'About ${left.inMinutes + 1} min left';
    return 'About ${left.inSeconds + 1} s left';
  }

  /// Slot [i] of "Best so far": a photo, or empty until one is found.
  Widget _bestSoFarTile(int i) {
    final picks = _progress.topPicks;
    final asset = i < picks.length ? _assetsById[picks[i].id] : null;
    if (asset == null) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image(
        image: AssetEntityImageProvider(asset,
            isOriginal: false, thumbnailSize: const ThumbnailSize.square(200)),
        fit: BoxFit.cover,
        gaplessPlayback: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Analysing')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: _preview == null
                      ? const Icon(Icons.photo, size: 96)
                      : ClipRRect(
                          key: ValueKey(_progress.done),
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(_preview!, fit: BoxFit.contain),
                        ),
                ),
              ),
            ),
            if (_progress.topPicks.isNotEmpty) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Best so far', style: theme.textTheme.titleSmall),
              ),
              const SizedBox(height: 8),
              // Equal slots that share the width, so it fits any screen.
              Row(
                children: [
                  for (var i = 0; i < _kBestSoFarSlots; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: _bestSoFarTile(i),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            LinearProgressIndicator(value: _progress.fraction),
            const SizedBox(height: 12),
            Text('${_progress.done} / ${widget.assets.length} photos',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(_eta, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              'Checking sharpness, light, faces and duplicates on your phone',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
