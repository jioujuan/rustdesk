import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Session-local UI, persistent custom shortcut buttons.
/// The callback must perform permission checks and send keys to the REMOTE peer.
class EnhancedShortcutToolbar extends StatefulWidget {
  const EnhancedShortcutToolbar(
      {Key? key, required this.onShortcut, required this.onRotate})
      : super(key: key);
  final void Function(String combination) onShortcut;
  final VoidCallback onRotate;

  @override
  State<EnhancedShortcutToolbar> createState() =>
      _EnhancedShortcutToolbarState();
}

class _EnhancedShortcutToolbarState extends State<EnhancedShortcutToolbar> {
  static const defaults = <String>[
    'Ctrl+C',
    'Ctrl+V',
    'Ctrl+X',
    'Ctrl+Z',
    'Ctrl+A',
    'Alt+Tab',
    'Win+D',
    'Win+E',
    'Esc',
    'Enter'
  ];
  List<String> items = List.of(defaults);
  bool expanded = false;
  bool editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<File> _storage() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/mate60pro_shortcuts_v1.json');
  }

  Future<void> _load() async {
    try {
      final file = await _storage();
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString());
      if (data is! List) return;
      final parsed = data.whereType<String>().where(_valid).take(24).toList();
      if (mounted && parsed.isNotEmpty) setState(() => items = parsed);
    } catch (e) {
      debugPrint('Cannot load shortcut configuration: $e');
    }
  }

  Future<void> _save() async {
    try {
      await (await _storage()).writeAsString(jsonEncode(items), flush: true);
    } catch (e) {
      debugPrint('Cannot save shortcut configuration: $e');
    }
  }

  static bool _valid(String text) {
    final parts =
        text.trim().toUpperCase().split('+').map((e) => e.trim()).toList();
    if (parts.isEmpty || parts.length > 5) return false;
    const modifiers = {'CTRL', 'ALT', 'SHIFT', 'WIN'};
    const keys = {
      'TAB',
      'ESC',
      'ENTER',
      'DELETE',
      'BACKSPACE',
      'SPACE',
      'UP',
      'DOWN',
      'LEFT',
      'RIGHT',
      'HOME',
      'END',
      'F1',
      'F2',
      'F3',
      'F4',
      'F5',
      'F6',
      'F7',
      'F8',
      'F9',
      'F10',
      'F11',
      'F12'
    };
    final last = parts.last;
    if (!(last.length == 1 && RegExp(r'^[A-Z0-9]$').hasMatch(last)) &&
        !keys.contains(last)) return false;
    return parts.sublist(0, parts.length - 1).every(modifiers.contains);
  }

  Future<void> _edit({int? index}) async {
    final controller =
        TextEditingController(text: index == null ? '' : items[index]);
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(index == null ? 'Add shortcut' : 'Edit shortcut'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Combination',
            hintText: 'Ctrl+V / Alt+Tab / Win+D',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || entered == null) return;
    if (!_valid(entered)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Invalid combination. Example: Ctrl+C, Alt+Tab, Win+D')));
      return;
    }
    setState(() {
      if (index == null) {
        if (items.length < 24) items.add(entered);
      } else {
        items[index] = entered;
      }
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black87,
      borderRadius: BorderRadius.circular(8),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: expanded ? 'Hide shortcuts' : 'Show shortcuts',
              visualDensity: VisualDensity.compact,
              color: Colors.white,
              onPressed: () => setState(() => expanded = !expanded),
              icon: Icon(expanded
                  ? Icons.keyboard_arrow_down
                  : Icons.keyboard_command_key),
            ),
            IconButton(
              tooltip: 'Rotate remote session',
              visualDensity: VisualDensity.compact,
              color: Colors.white,
              onPressed: widget.onRotate,
              icon: const Icon(Icons.screen_rotation),
            ),
            if (expanded) ...[
              IconButton(
                tooltip: 'Edit shortcuts',
                color: Colors.white,
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => editing = !editing),
                icon: const Icon(Icons.edit, size: 19),
              ),
              if (editing)
                IconButton(
                  tooltip: 'Add shortcut',
                  color: Colors.white,
                  visualDensity: VisualDensity.compact,
                  onPressed: items.length < 24 ? () => _edit() : null,
                  icon: const Icon(Icons.add),
                ),
            ],
          ]),
          if (expanded)
            SizedBox(
              height: editing ? 76 : 47,
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorder: (oldIndex, newIndex) {
                  if (!editing) return;
                  setState(() {
                    if (newIndex > oldIndex) newIndex--;
                    final value = items.removeAt(oldIndex);
                    items.insert(newIndex, value);
                  });
                  _save();
                },
                itemBuilder: (ctx, index) => Padding(
                  key: ValueKey('$index-${items[index]}'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(64, 38)),
                      onPressed: editing
                          ? () => _edit(index: index)
                          : () => widget.onShortcut(items[index]),
                      child: Text(items[index]),
                    ),
                    if (editing)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        ReorderableDragStartListener(
                            index: index,
                            child: const Icon(Icons.drag_handle,
                                color: Colors.white, size: 22)),
                        InkWell(
                            onTap: () {
                              setState(() => items.removeAt(index));
                              _save();
                            },
                            child: const Icon(Icons.delete_outline,
                                color: Colors.white, size: 20)),
                      ])
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
