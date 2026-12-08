import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';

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
      MaterialPageRoute(builder: (_) => ResultsScreen(result: result)),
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
