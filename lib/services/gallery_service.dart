import 'package:photo_manager/photo_manager.dart';

/// Thin wrapper around photo_manager: permissions, albums, trip queries.
class GalleryService {
  const GalleryService();

  /// Asks for photo access. True if full or limited access was granted.
  Future<bool> requestAccess() async {
    final state = await PhotoManager.requestPermissionExtend();
    return state.hasAccess;
  }

  Future<void> openSettings() => PhotoManager.openSetting();

  FilterOptionGroup _filter({DateTime? from, DateTime? to}) {
    return FilterOptionGroup(
      imageOption: const FilterOption(
        sizeConstraint: SizeConstraint(ignoreSize: true),
      ),
      createTimeCond: DateTimeCond(
        min: from ?? DateTime.fromMillisecondsSinceEpoch(0),
        max: to ?? DateTime.now().add(const Duration(days: 1)),
      ),
      orders: [
        const OrderOption(type: OrderOptionType.createDate, asc: true),
      ],
    );
  }

  /// Image albums; the first one is usually "Recent" / "All photos".
  Future<List<AssetPathEntity>> albums({DateTime? from, DateTime? to}) {
    return PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: _filter(from: from, to: to),
    );
  }

  /// The photos of album [albumId] taken from [from] up to (not including)
  /// [to]; empty if the album is gone or has no photos in those dates.
  Future<List<AssetEntity>> photosOfTrip(
      String albumId, DateTime from, DateTime to) async {
    final all = await albums(from: from, to: to);
    for (final a in all) {
      if (a.id == albumId) return photosIn(a);
    }
    return const [];
  }

  /// All photos in [album] (already filtered by the dates the album list was
  /// queried with), oldest first.
  Future<List<AssetEntity>> photosIn(AssetPathEntity album) async {
    final count = await album.assetCountAsync;
    if (count == 0) return const [];
    return album.getAssetListRange(start: 0, end: count);
  }
}
