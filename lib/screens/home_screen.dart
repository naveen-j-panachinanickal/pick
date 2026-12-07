import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';

import '../services/gallery_service.dart';
import 'analyze_screen.dart';

/// Choose the trip: a date range and an album.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _gallery = const GalleryService();

  bool? _hasAccess;
  bool _loading = false;
  late DateTimeRange _range;
  List<AssetPathEntity> _albums = const [];
  final Map<String, int> _counts = {};
  AssetPathEntity? _album;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _range = DateTimeRange(
      start: today.subtract(const Duration(days: 7)),
      end: today,
    );
    _init();
  }

  Future<void> _init() async {
    final ok = await _gallery.requestAccess();
    if (!mounted) return;
    setState(() => _hasAccess = ok);
    if (ok) await _loadAlbums();
  }

  /// End of the selected end day, so photos from that day are included.
  DateTime get _rangeEnd => _range.end.add(const Duration(days: 1));

  Future<void> _loadAlbums() async {
    setState(() => _loading = true);
    final albums = await _gallery.albums(from: _range.start, to: _rangeEnd);
    final counts = <String, int>{};
    for (final a in albums) {
      counts[a.id] = await a.assetCountAsync;
    }
    if (!mounted) return;
    setState(() {
      _albums = albums.where((a) => (counts[a.id] ?? 0) > 0).toList();
      _counts
        ..clear()
        ..addAll(counts);
      _album = _albums.isEmpty
          ? null
          : _albums.firstWhere((a) => a.id == _album?.id,
              orElse: () => _albums.first);
      _loading = false;
    });
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _range,
      helpText: 'When was your trip?',
    );
    if (picked == null) return;
    setState(() => _range = picked);
    await _loadAlbums();
  }

  Future<void> _analyze() async {
    final album = _album;
    if (album == null) return;
    final assets = await _gallery.photosIn(album);
    if (!mounted || assets.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AnalyzeScreen(assets: assets)),
    );
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_hasAccess == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_hasAccess == false) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.photo_library_outlined, size: 64),
                const SizedBox(height: 16),
                Text('Pick needs access to your photos',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                const Text(
                  'Photos are analysed on this phone. Nothing is uploaded.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () async {
                    await _gallery.openSettings();
                    await _init();
                  },
                  child: const Text('Open settings'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final count = _album == null ? 0 : (_counts[_album!.id] ?? 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Pick')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Find the best photos from your trip',
              style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Pick removes blurry shots and duplicates, then ranks the rest for '
            'social posts, wallpapers and prints.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 28),
          Text('1. Trip dates', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickRange,
            icon: const Icon(Icons.date_range),
            label: Text('${_fmt(_range.start)}  →  ${_fmt(_range.end)}'),
          ),
          const SizedBox(height: 24),
          Text('2. Album', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_loading)
            const LinearProgressIndicator()
          else if (_albums.isEmpty)
            const Text('No photos in these dates.')
          else
            DropdownButtonFormField<String>(
              key: ValueKey(_album?.id),
              initialValue: _album?.id,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: [
                for (final a in _albums)
                  DropdownMenuItem(
                    value: a.id,
                    child: Text('${a.name}  (${_counts[a.id] ?? 0})'),
                  ),
              ],
              onChanged: (id) => setState(
                  () => _album = _albums.firstWhere((a) => a.id == id)),
            ),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: count == 0 || _loading ? null : _analyze,
            icon: const Icon(Icons.auto_awesome),
            label: Text(count == 0 ? 'Analyse' : 'Analyse $count photos'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }
}
