import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../ai/analysis_cache.dart';
import '../services/gallery_service.dart';
import '../services/trip_history.dart';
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
  List<Trip> _trips = const [];
  bool _opening = false;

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
    if (ok) await Future.wait([_loadAlbums(), _loadTrips()]);
  }

  Future<TripHistory> _history() async {
    final h = TripHistory(await privateFile(kTripHistoryFileName));
    await h.load();
    return h;
  }

  Future<void> _loadTrips() async {
    final h = await _history();
    if (mounted) setState(() => _trips = h.trips);
  }

  /// Opens a trip from the list again: its photos are remembered, so only
  /// new or edited ones are analysed.
  Future<void> _openTrip(Trip trip) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final assets = await _gallery.photosOfTrip(
          trip.albumId, trip.from, trip.to.add(const Duration(days: 1)));
      if (!mounted) return;
      if (assets.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('The photos of this trip are no longer on the '
                'phone.')));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AnalyzeScreen(assets: assets, trip: (
          albumId: trip.albumId,
          albumName: trip.albumName,
          from: trip.from,
          to: trip.to,
        )),
      ));
      await _loadTrips();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Removes the trip from the list and forgets its photos' measurements
  /// (except those another trip still uses). The photos themselves stay.
  Future<void> _forgetTrip(Trip trip) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forget this trip?'),
        content: const Text('Pick forgets what it found in these photos. '
            'Your photos stay in your gallery.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Forget')),
        ],
      ),
    );
    if (sure != true) return;
    final h = await _history();
    final unused = h.forget(trip);
    await h.save();
    final cache = AnalysisCache(await privateFile(kAnalysisCacheFileName));
    await cache.load();
    unused.forEach(cache.remove);
    await cache.save();
    await _loadTrips();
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
      MaterialPageRoute(
          builder: (_) => AnalyzeScreen(assets: assets, trip: (
                albumId: album.id,
                albumName: album.name,
                from: _range.start,
                to: _range.end,
              ))),
    );
    await _loadTrips();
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
          if (_trips.isNotEmpty) ...[
            const SizedBox(height: 28),
            Text('Your trips', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_opening) const LinearProgressIndicator(),
            for (final t in _trips)
              _TripCard(
                trip: t,
                dates: '${_fmt(t.from)} → ${_fmt(t.to)}',
                onOpen: () => _openTrip(t),
                onForget: () => _forgetTrip(t),
              ),
            const SizedBox(height: 12),
            Text('Or pick a new trip', style: theme.textTheme.titleMedium),
          ],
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

/// One trip in "Your trips": its best photo, album, dates and photo count.
class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.dates,
    required this.onOpen,
    required this.onForget,
  });

  final Trip trip;
  final String dates;
  final VoidCallback onOpen;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final cover = trip.coverId;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onOpen,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox.square(
            dimension: 56,
            child: cover == null
                ? const Icon(Icons.photo)
                : FutureBuilder<AssetEntity?>(
                    future: AssetEntity.fromId(cover),
                    builder: (context, snap) {
                      final asset = snap.data;
                      if (asset == null) return const Icon(Icons.photo);
                      return Image(
                        image: AssetEntityImageProvider(asset,
                            isOriginal: false,
                            thumbnailSize: const ThumbnailSize.square(160)),
                        fit: BoxFit.cover,
                      );
                    },
                  ),
          ),
        ),
        title: Text(trip.albumName),
        subtitle: Text('$dates · ${trip.photoCount} photos'),
        trailing: PopupMenuButton<String>(
          onSelected: (_) => onForget(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'forget', child: Text('Forget this trip')),
          ],
        ),
      ),
    );
  }
}
