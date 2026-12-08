import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';

import '../ai/horizon.dart';
import '../ai/photo_editor.dart';
import '../ai/photo_tips.dart';
import '../ai/pipeline.dart';
import '../ai/share.dart';
import '../widgets/make_it_great.dart';

/// The edit, made from Pick's suggestions: every slider starts at the
/// suggested value. Hold the photo to see the original. "Save copy" adds a
/// new photo to the gallery; the original is never changed.
class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.asset,
    required this.tips,
    this.straighten,
    this.faces = const [],
  });

  final AssetEntity asset;
  final List<PhotoTip> tips;

  /// Suggested rotation in degrees, or null when the photo isn't tilted.
  final double? straighten;

  /// Where the faces are, so crops keep them in the frame.
  final List<FaceArea> faces;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  /// Longest side of the on-screen preview, and of the saved copy.
  static const int _previewSide = 1080;
  static const int _saveSide = 4096;

  late Adjustments _adj = adjustmentsFor(widget.tips);
  late bool _straightenOn = widget.straighten != null;
  late double _rotate = widget.straighten ?? 0;
  CropShape _crop = CropShape.original;
  Uint8List? _original;
  Uint8List? _edited;
  bool _showOriginal = false;
  bool _saving = false;
  bool _sharing = false;
  int _renderId = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final thumb = await thumbnailOf(widget.asset, _previewSide, quality: 95);
    if (!mounted || thumb == null) return;
    setState(() => _original = thumb);
    _render();
  }

  Future<void> _render() async {
    final original = _original;
    if (original == null) return;
    final id = ++_renderId;
    final out = await compute(
        renderEdit, _job(original, _previewSide));
    // A newer slider position may have started rendering meanwhile.
    if (!mounted || id != _renderId || out == null) return;
    setState(() => _edited = out);
  }

  void _set(Adjustment a, int v) {
    setState(() => _adj = _adj.withValue(a, v));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), _render);
  }

  Geometry get _geometry => Geometry(
        rotate: _straightenOn ? _rotate : 0,
        crop: _crop,
      );

  /// Nothing to save: no colour change, no rotation, no crop.
  bool get _unchanged => _adj.isNone && _geometry.isNone;

  EditJob _job(Uint8List bytes, int maxSide, {int quality = 90}) => EditJob(
        bytes,
        _adj,
        geometry: _geometry,
        faces: widget.faces,
        maxSide: maxSide,
        quality: quality,
      );

  void _update(VoidCallback change) {
    setState(change);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), _render);
  }

  void _resetToSuggestions() {
    setState(() {
      _adj = adjustmentsFor(widget.tips);
      _straightenOn = widget.straighten != null;
      _rotate = widget.straighten ?? 0;
      _crop = CropShape.original;
    });
    _render();
  }

  /// The edit at full size, made from the original photo.
  Future<Uint8List> _renderFull() async {
    final original = await widget.asset.originBytes;
    if (original == null) throw StateError('Couldn\'t read the photo');
    final out = await compute(
      renderEdit,
      _job(original, _saveSide, quality: 92),
    );
    if (out == null) throw StateError('Couldn\'t edit the photo');
    return out;
  }

  /// Shares the edit without saving it to the gallery.
  Future<void> _share() async {
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final out = await _renderFull();
      await shareJpeg(out, 'Pick_${DateTime.now().millisecondsSinceEpoch}.jpg');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Couldn\'t share: $e')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  bool get _busy => _saving || _sharing;

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final out = await _renderFull();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await PhotoManager.editor.saveImage(
        out,
        filename: 'Pick_$stamp.jpg',
        title: 'Pick_$stamp',
        creationDate: widget.asset.createDateTime,
      );
      messenger.showSnackBar(const SnackBar(
        content:
            Text('Saved a copy to your gallery. The original is unchanged.'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Couldn\'t save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggested = adjustmentsFor(widget.tips);
    final shown = _showOriginal ? _original : (_edited ?? _original);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit'),
        actions: [
          TextButton(
            onPressed: _resetToSuggestions,
            child: const Text('Reset'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: GestureDetector(
              onLongPressStart: (_) => setState(() => _showOriginal = true),
              onLongPressEnd: (_) => setState(() => _showOriginal = false),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (shown == null)
                    const Center(child: CircularProgressIndicator())
                  else
                    Image.memory(shown, fit: BoxFit.contain, gaplessPlayback: true),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _showOriginal ? 'Original' : 'Hold to see original',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [
                // Crop: one shape at a time.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in CropShape.values)
                      ChoiceChip(
                        label: Text(c.label),
                        selected: _crop == c,
                        onSelected: (_) => _update(() => _crop = c),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                // Straighten: ticked when Pick found a tilt.
                Row(
                  children: [
                    Checkbox(
                      value: _straightenOn,
                      onChanged: (v) =>
                          _update(() => _straightenOn = v ?? false),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Straighten'),
                          Text(
                            widget.straighten != null
                                ? 'suggested ${degreesLabel(widget.straighten!)}'
                                : 'No tilt found; turn by hand',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary),
                          ),
                        ],
                      ),
                    ),
                    Text(degreesLabel(_straightenOn ? _rotate : 0),
                        style: theme.textTheme.labelLarge),
                  ],
                ),
                if (_straightenOn)
                  Slider(
                    value: _rotate,
                    min: -kMaxTilt,
                    max: kMaxTilt,
                    divisions: (kMaxTilt * 20).round(),
                    onChanged: (v) =>
                        _update(() => _rotate = (v * 10).round() / 10),
                  ),
                const Divider(),
                for (final a in Adjustment.values)
                  Row(
                    children: [
                      Icon(iconFor(a), size: 20),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 92,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.label),
                            if (suggested[a] != 0)
                              Text(
                                'suggested ${suggested[a] > 0 ? '+' : ''}${suggested[a]}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _adj[a].toDouble(),
                          min: a.min.toDouble(),
                          max: a.max.toDouble(),
                          divisions: a.max - a.min,
                          onChanged: (v) => _set(a, v.round()),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(
                          _adj[a] > 0 ? '+${_adj[a]}' : '${_adj[a]}',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: _sharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.share_outlined),
                      label: Text(_sharing ? 'Preparing…' : 'Share'),
                      onPressed: _busy ? null : _share,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_alt),
                      label: Text(_saving ? 'Saving…' : 'Save copy'),
                      onPressed: _busy || _unchanged ? null : _save,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
