import 'package:material_ui/material_ui.dart';

import '../ai/people_grouper.dart';
import '../ai/pipeline.dart';
import '../models/photo_analysis.dart';
import '../widgets/photo_tile.dart';
import 'photo_detail_screen.dart';

/// Every photo of one person, best first: "more of Ram".
class PersonScreen extends StatefulWidget {
  const PersonScreen({
    super.key,
    required this.result,
    required this.people,
    required this.person,
    required this.useCase,
  });

  final AnalysisResult result;
  final PeopleResult people;
  final Person person;
  final UseCase useCase;

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  PeopleMode _mode = PeopleMode.includes;

  Person get person => widget.person;

  List<PhotoAnalysis> get _photos {
    final ids = widget.people.photosOf(person, _mode).toSet();
    return widget.result.photos.where((p) => ids.contains(p.id)).toList()
      ..sort((a, b) => b.scores
          .forUseCase(widget.useCase)
          .compareTo(a.scores.forUseCase(widget.useCase)));
  }

  Future<void> _rename() async {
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

  @override
  Widget build(BuildContext context) {
    final photos = _photos;
    final avatar = person.bestFace.avatar;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundImage: avatar == null ? null : MemoryImage(avatar),
            ),
            const SizedBox(width: 12),
            Flexible(child: Text(person.label, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Name this person',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _rename,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                SegmentedButton<PeopleMode>(
                  segments: const [
                    ButtonSegment(
                        value: PeopleMode.includes, label: Text('All photos')),
                    ButtonSegment(value: PeopleMode.only, label: Text('Alone')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                  showSelectedIcon: false,
                ),
                const Spacer(),
                Text('${photos.length} photos',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Expanded(
            child: photos.isEmpty
                ? const Center(child: Text('Nothing here'))
                : GridView.builder(
                    padding: const EdgeInsets.all(4),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemCount: photos.length,
                    itemBuilder: (context, i) {
                      final p = photos[i];
                      return PhotoTile(
                        asset: widget.result.assets[p.id]!,
                        score: p.scores.forUseCase(widget.useCase),
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(
                              builder: (_) => PhotoDetailScreen(
                                result: widget.result,
                                photos: photos,
                                initialIndex: i,
                                useCase: widget.useCase,
                                people: widget.people,
                              ),
                            ))
                            .then((_) {
                          if (mounted) setState(() {});
                        }),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
