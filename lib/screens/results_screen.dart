import 'package:material_ui/material_ui.dart';

import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';
import '../widgets/photo_tile.dart';
import 'photo_detail_screen.dart';

/// Ranked results in tabs: Best / Social / Wallpaper / Print / Rejected.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.result});

  final AnalysisResult result;

  /// How many photos per tab get a "#rank" badge (the suggested picks).
  static const int topPicks = 20;

  @override
  Widget build(BuildContext context) {
    final rejected = result.rejected();
    return DefaultTabController(
      length: UseCase.values.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your picks'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final u in UseCase.values) Tab(text: u.label),
              Tab(text: 'Skipped (${rejected.length})'),
            ],
          ),
        ),
        body: Column(
          children: [
            _Summary(result: result, rejected: rejected.length),
            Expanded(
              child: TabBarView(
                children: [
                  for (final u in UseCase.values)
                    _Grid(
                      result: result,
                      photos: result.ranked(u),
                      useCase: u,
                      showRanks: true,
                    ),
                  _Grid(
                    result: result,
                    photos: rejected,
                    useCase: UseCase.best,
                    showRanks: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.result, required this.rejected});

  final AnalysisResult result;
  final int rejected;

  @override
  Widget build(BuildContext context) {
    final total = result.photos.length;
    final kept = total - rejected;
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        '$total photos · ${result.groupCount} unique scenes · '
        '$kept worth a look · $rejected skipped'
        '${result.skipped > 0 ? ' · ${result.skipped} unreadable' : ''}',
        style: style,
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.result,
    required this.photos,
    required this.useCase,
    required this.showRanks,
  });

  final AnalysisResult result;
  final List<PhotoAnalysis> photos;
  final UseCase useCase;
  final bool showRanks;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return const Center(child: Text('Nothing here'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final p = photos[i];
        final asset = result.assets[p.id]!;
        final isTop = showRanks && i < ResultsScreen.topPicks;
        return PhotoTile(
          asset: asset,
          score: p.scores.forUseCase(useCase),
          rank: isTop ? i + 1 : null,
          dimmed: showRanks && !isTop,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PhotoDetailScreen(
              result: result,
              photos: photos,
              initialIndex: i,
              useCase: useCase,
              showRanks: showRanks,
            ),
          )),
        );
      },
    );
  }
}
