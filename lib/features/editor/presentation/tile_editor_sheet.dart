import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/providers.dart';
import '../../../core/assets/stored_image.dart';
import '../../../core/models/board.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/tile.dart';

/// Result of editing a tile in the sheet.
class TileEditResult {
  TileEditResult(this.tile, {this.delete = false});
  final Tile tile;
  final bool delete;
}

/// Bottom sheet to create or edit a tile. Spoken text is chosen separately from
/// display text (spec). Images are imported into app-private storage. Category
/// tiles can target another board.
class TileEditorSheet extends ConsumerStatefulWidget {
  const TileEditorSheet({super.key, required this.tile, required this.boards});

  final Tile tile;
  final List<Board> boards;

  static Future<TileEditResult?> show(
    BuildContext context, {
    required Tile tile,
    required List<Board> boards,
  }) {
    return showModalBottomSheet<TileEditResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TileEditorSheet(tile: tile, boards: boards),
    );
  }

  @override
  ConsumerState<TileEditorSheet> createState() => _TileEditorSheetState();
}

class _TileEditorSheetState extends ConsumerState<TileEditorSheet> {
  late TextEditingController _label;
  late TextEditingController _spoken;
  late TextEditingController _emoji;
  late TileKind _kind;
  late ColorRole _role;
  String? _assetRef;
  String? _targetBoardId;

  @override
  void initState() {
    super.initState();
    final t = widget.tile;
    _label = TextEditingController(text: t.label);
    _spoken = TextEditingController(text: t.spokenText);
    _emoji = TextEditingController(text: t.emoji ?? '');
    _kind = t.kind == TileKind.empty ? TileKind.word : t.kind;
    _role = t.colorRole == ColorRole.neutral ? ColorRole.noun : t.colorRole;
    _assetRef = t.assetRef;
    _targetBoardId = t.targetBoardId;
  }

  @override
  void dispose() {
    _label.dispose();
    _spoken.dispose();
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    final stored = await ref.read(imageStoreProvider).importImage(file);
    if (mounted) setState(() => _assetRef = stored);
  }

  void _save() {
    final label = _label.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter a label')));
      return;
    }
    final updated = widget.tile.copyWith(
      kind: _kind,
      label: label,
      spokenText: _spoken.text.trim().isEmpty ? label : _spoken.text.trim(),
      emoji: _emoji.text.trim().isEmpty ? null : _emoji.text.trim(),
      colorRole: _kind == TileKind.category ? ColorRole.category : _role,
      assetRef: _assetRef,
      targetBoardId: _kind == TileKind.category ? _targetBoardId : null,
    );
    Navigator.of(context).pop(TileEditResult(updated));
  }

  @override
  Widget build(BuildContext context) {
    final isNew =
        widget.tile.label.isEmpty && widget.tile.kind == TileKind.empty;
    final otherBoards = widget.boards
        .where((b) => b.id != widget.tile.boardId)
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isNew ? 'Add tile' : 'Edit tile',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),

            // Kind: word or category folder.
            SegmentedButton<TileKind>(
              segments: const [
                ButtonSegment(value: TileKind.word, label: Text('Word')),
                ButtonSegment(
                  value: TileKind.category,
                  label: Text('Category'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _label,
              decoration: const InputDecoration(
                labelText: 'Display text',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_kind == TileKind.word)
              TextField(
                controller: _spoken,
                decoration: const InputDecoration(
                  labelText:
                      'Spoken text (optional — defaults to display text)',
                  border: OutlineInputBorder(),
                ),
              ),
            if (_kind == TileKind.word) const SizedBox(height: 12),

            // Symbol: emoji or image.
            Row(
              children: [
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _emoji,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24),
                    decoration: const InputDecoration(
                      labelText: 'Emoji',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (_assetRef != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: StoredImage(_assetRef!),
                      ),
                    ),
                  ),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Camera'),
                      ),
                      if (_assetRef != null)
                        TextButton(
                          onPressed: () => setState(() => _assetRef = null),
                          child: const Text('Remove image'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_kind == TileKind.word) ...[
              const Text('Colour category'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final role in const [
                    ColorRole.pronoun,
                    ColorRole.action,
                    ColorRole.noun,
                    ColorRole.descriptor,
                    ColorRole.urgent,
                  ])
                    ChoiceChip(
                      label: Text(_roleLabel(role)),
                      selected: _role == role,
                      onSelected: (_) => setState(() => _role = role),
                    ),
                ],
              ),
            ],

            if (_kind == TileKind.category) ...[
              const Text('Opens board'),
              DropdownButton<String>(
                isExpanded: true,
                value: otherBoards.any((b) => b.id == _targetBoardId)
                    ? _targetBoardId
                    : null,
                hint: const Text('Choose a board'),
                items: [
                  for (final b in otherBoards)
                    DropdownMenuItem(value: b.id, child: Text(b.title)),
                ],
                onChanged: (v) => setState(() => _targetBoardId = v),
              ),
            ],

            const SizedBox(height: 16),
            Row(
              children: [
                if (!isNew)
                  TextButton.icon(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(TileEditResult(widget.tile, delete: true)),
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text(
                      'Delete',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _roleLabel(ColorRole r) => switch (r) {
    ColorRole.pronoun => 'Pronoun',
    ColorRole.action => 'Action',
    ColorRole.noun => 'Noun',
    ColorRole.descriptor => 'Feeling',
    ColorRole.urgent => 'Urgent',
    ColorRole.category => 'Category',
    ColorRole.neutral => 'Neutral',
  };
}
