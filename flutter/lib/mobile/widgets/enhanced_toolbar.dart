import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// A high-contrast toolbar for mobile remote sessions.
/// Keeps the V2 JSON filename so existing saved shortcuts are preserved.
class EnhancedShortcutToolbar extends StatefulWidget {
  const EnhancedShortcutToolbar({
    Key? key,
    required this.onShortcut,
    required this.onRotate,
  }) : super(key: key);

  final void Function(String combination) onShortcut;
  final VoidCallback onRotate;

  @override
  State<EnhancedShortcutToolbar> createState() =>
      _EnhancedShortcutToolbarState();
}

class _EnhancedShortcutToolbarState extends State<EnhancedShortcutToolbar> {
  static const Color _panel = Color(0xFF101827);
  static const Color _buttonBackground = Color(0xFF263653);
  static const Color _buttonBorder = Color(0xFF8298BA);
  static const Color _foreground = Colors.white;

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
    'Enter',
  ];

  List<String> items = List<String>.of(defaults);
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
      if (mounted) setState(() => items = parsed);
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
    final parts = text
        .trim()
        .toUpperCase()
        .split('+')
        .map((value) => value.trim())
        .toList();
    if (parts.isEmpty || parts.length > 5 || parts.any((s) => s.isEmpty)) {
      return false;
    }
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
      'F12',
    };
    final last = parts.last;
    if (!(last.length == 1 && RegExp(r'^[A-Z0-9]$').hasMatch(last)) &&
        !keys.contains(last)) {
      return false;
    }
    final modifiersInInput = parts.sublist(0, parts.length - 1);
    return modifiersInInput.every(modifiers.contains) &&
        modifiersInInput.toSet().length == modifiersInInput.length;
  }

  Future<void> _edit({int? index}) async {
    // Show this sheet on the root navigator so it can gain keyboard focus
    // independently of the remote canvas and its pointer/keyboard listeners.
    final controller = TextEditingController(
      text: index == null ? '' : items[index],
    );
    final focusNode = FocusNode(debugLabel: 'EnhancedShortcutEditor');
    bool focusRequested = false;
    try {
      final entered = await showModalBottomSheet<String>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: _panel,
        builder: (sheetContext) {
          if (!focusRequested) {
            focusRequested = true;
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              if (!focusNode.canRequestFocus) return;
              focusNode.requestFocus();
              // Huawei Android compatibility layers sometimes do not show
              // the IME solely in response to autofocus.
              await SystemChannels.textInput
                  .invokeMethod<void>('TextInput.show');
            });
          }
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  index == null ? 'Add shortcut' : 'Edit shortcut',
                  style: const TextStyle(
                    color: _foreground,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  readOnly: false,
                  enableInteractiveSelection: true,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(color: _foreground, fontSize: 18),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    labelText: 'Key combination',
                    hintText: 'Ctrl+C, Alt+Tab, Win+D',
                    labelStyle: const TextStyle(color: Color(0xFFD6E2F4)),
                    hintStyle: const TextStyle(color: Color(0xFFBCCBDD)),
                    filled: true,
                    fillColor: _buttonBackground,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: _buttonBorder),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide:
                          const BorderSide(color: Colors.white, width: 2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onSubmitted: (value) =>
                      Navigator.of(sheetContext).pop(value.trim()),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Supports A-Z, 0-9, F1-F12 and named keys, with Ctrl / Alt / Shift / Win.',
                  style: TextStyle(color: Color(0xFFD6E2F4), fontSize: 12),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Cancel',
                          style: TextStyle(color: _foreground)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF416DCE),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(sheetContext)
                          .pop(controller.text.trim()),
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
      if (!mounted || entered == null) return;
      if (!_valid(entered)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
            'Invalid shortcut. Example: Ctrl+C, Alt+Tab, Win+D',
          )),
        );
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
    } finally {
      controller.dispose();
      focusNode.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _panel,
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: expanded ? 'Hide shortcuts' : 'Show shortcuts',
                  visualDensity: VisualDensity.compact,
                  color: _foreground,
                  onPressed: () => setState(() => expanded = !expanded),
                  icon: Icon(expanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_command_key),
                ),
                IconButton(
                  tooltip: 'Rotate remote session',
                  visualDensity: VisualDensity.compact,
                  color: _foreground,
                  onPressed: widget.onRotate,
                  icon: const Icon(Icons.screen_rotation),
                ),
                if (expanded) ...[
                  IconButton(
                    tooltip: 'Edit shortcuts',
                    color: _foreground,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => editing = !editing),
                    icon: const Icon(Icons.edit, size: 19),
                  ),
                  if (editing)
                    IconButton(
                      tooltip: 'Add shortcut',
                      color: _foreground,
                      visualDensity: VisualDensity.compact,
                      onPressed: items.length < 24 ? () => _edit() : null,
                      icon: const Icon(Icons.add),
                    ),
                ],
              ],
            ),
            if (expanded)
              SizedBox(
                height: editing ? 81 : 52,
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
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _buttonBackground,
                            foregroundColor: _foreground,
                            disabledForegroundColor: _foreground,
                            side: const BorderSide(color: _buttonBorder),
                            minimumSize: const Size(64, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: editing
                              ? () => _edit(index: index)
                              : () => widget.onShortcut(items[index]),
                          child: Text(items[index],
                              style: const TextStyle(
                                color: _foreground,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              )),
                        ),
                        if (editing)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: const Icon(Icons.drag_handle,
                                    color: _foreground, size: 22),
                              ),
                              InkWell(
                                onTap: () {
                                  setState(() => items.removeAt(index));
                                  _save();
                                },
                                child: const Icon(Icons.delete_outline,
                                    color: _foreground, size: 20),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
