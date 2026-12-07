import 'package:material_ui/material_ui.dart';

import '../ai/people_finder.dart';
import '../ai/people_grouper.dart';
import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';
import '../widgets/photo_tile.dart';
import 'photo_detail_screen.dart';

/// Ranked results in tabs: Best / Social / Wallpaper / Print / Skipped,
/// optionally filtered by people ("Ram alone", "Ram and Sree together").
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.result});

  final AnalysisResult result;

  /// How many photos per tab get a "#rank" badge (the suggested picks).
  static const int topPicks = 20;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  PeopleResult? _people;
  final Set<int> _selected = {};
  PeopleMode _mode = PeopleMode.only;

  AnalysisResult get result => widget.result;

  bool get _hasFaces => result.photos.any((p) => p.faceBoxes.isNotEmpty);

  List<PhotoAnalysis> _filter(List<PhotoAnalysis> photos) {
    final people = _people;
    if (people == null || _selected.isEmpty) return photos;
    return photos
        .where((p) => people.matches(p.id, _selected, _mode))
        .toList();
  }

  Future<void> _findPeople() async {
    final finder = PeopleFinder();
    final progress = ValueNotifier<(int, int)>((0, 0));
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Finding people'),
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: progress,
          builder: (context, value, _) {
            final (done, total) = value;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                    value: total == 0 ? null : done / total),
                const SizedBox(height: 12),
                Text(total == 0
                    ? 'Loading the face model…'
                    : '$done of $total photos with faces'),
                const SizedBox(height: 8),
                const Text('Faces stay on this phone and are never uploaded.'),
              ],
            );
          },
        ),
        actions: [
          TextButton(onPressed: finder.cancel, child: const Text('Stop')),
        ],
      ),
    );
    PeopleResult? found;
    Object? error;
    try {
      found = await finder.run(
        result,
        onProgress: (done, total) => progress.value = (done, total),
      );
    } catch (e) {
      error = e;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    if (error != null || found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Couldn\'t find people: $error')),
      );
      return;
    }
    setState(() {
      _people = found;
      _selected.clear();
    });
    if (found.visible().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No one appears in more than one photo.')));
    }
  }

  Future<void> _rename(Person person) async {
    final controller = TextEditingController(text: person.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Who is this?'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Name'),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null) return;
    setState(() => person.name = name.trim().isEmpty ? null : name.trim());
  }

  String _filterLabel() {
    final people = _people!;
    final names = [
      for (final p in people.people)
        if (_selected.contains(p.id)) p.label,
    ];
    final who = names.length == 1
        ? names.first
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    return _mode == PeopleMode.only
        ? (names.length == 1 ? '$who alone' : '$who, just them')
        : 'Photos with $who';
  }

  @override
  Widget build(BuildContext context) {
    final rejected = _filter(result.rejected());
    return DefaultTabController(
      length: UseCase.values.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your picks'),
          actions: [
            if (_hasFaces)
              IconButton(
                tooltip: _people == null ? 'Find people' : 'Find people again',
                icon: const Icon(Icons.people_alt_outlined),
                onPressed: _findPeople,
              ),
          ],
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
            if (_people != null) _peopleBar(context),
            _Summary(
              result: result,
              rejected: result.rejected().length,
              filter: _selected.isEmpty ? null : _filterLabel(),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final u in UseCase.values)
                    _Grid(
                      result: result,
                      photos: _filter(result.ranked(u)),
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

  Widget _peopleBar(BuildContext context) {
    final people = _people!.visible();
    if (people.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 96,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            scrollDirection: Axis.horizontal,
            itemCount: people.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final p = people[i];
              final selected = _selected.contains(p.id);
              final avatar = p.bestFace.avatar;
              return GestureDetector(
                onTap: () => setState(() =>
                    selected ? _selected.remove(p.id) : _selected.add(p.id)),
                onLongPress: () => _rename(p),
                child: SizedBox(
                  width: 64,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 3,
                            color: selected
                                ? theme.colorScheme.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 24,
                          backgroundImage:
                              avatar == null ? null : MemoryImage(avatar),
                          child: avatar == null
                              ? Text(p.label.substring(0, 1))
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.label} · ${p.photoIds.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: selected ? FontWeight.bold : null,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Row(
            children: [
              if (_selected.isEmpty)
                Expanded(
                  child: Text(
                    'Tap faces to filter · long-press to name',
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else ...[
                SegmentedButton<PeopleMode>(
                  segments: [
                    for (final m in PeopleMode.values)
                      ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                  showSelectedIcon: false,
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  child: const Text('Clear'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.result,
    required this.rejected,
    this.filter,
  });

  final AnalysisResult result;
  final int rejected;
  final String? filter;

  @override
  Widget build(BuildContext context) {
    final total = result.photos.length;
    final kept = total - rejected;
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        filter ??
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
