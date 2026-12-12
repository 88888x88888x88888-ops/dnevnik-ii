import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../l10n/app_strings.dart';
import '../providers/diary_controller.dart';
import '../theme/app_theme.dart';
import 'spoiler_text.dart';

class CreateEntrySheet extends ConsumerStatefulWidget {
  final bool autoStartDictation;
  final ImageSource? autoPickSource;
  final String? initialDate;

  const CreateEntrySheet({
    super.key,
    this.autoStartDictation = false,
    this.autoPickSource,
    this.initialDate,
  });

  @override
  ConsumerState<CreateEntrySheet> createState() => _CreateEntrySheetState();
}

class _CreateEntrySheetState extends ConsumerState<CreateEntrySheet> {
  final _textCtrl = TextEditingController();
  final _speech = SpeechToText();
  final _picker = ImagePicker();

  bool _speechAvailable = false;
  bool _isListening = false;
  bool _hasTextSelection = false;
  int? _selectedPhotoIndex;
  String _textBeforeDictation = '';
  final List<String> _photoPaths = [];

  String get _entryDate =>
      widget.initialDate ?? DateTime.now().toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    _textCtrl.addListener(_onTextChanged);
    _initSpeech();
    if (widget.autoPickSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickPhoto(widget.autoPickSource!);
      });
    }
  }

  @override
  void dispose() {
    _textCtrl.removeListener(_onTextChanged);
    _speech.stop();
    _textCtrl.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final sel = _textCtrl.selection;
    final hasSel = sel.isValid && sel.start != sel.end;
    if (hasSel != _hasTextSelection) {
      setState(() => _hasTextSelection = hasSel);
    }
  }

  Future<void> _initSpeech() async {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'done' || status == 'notListening') {
          setState(() => _isListening = false);
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isListening = false);
      },
    );
    if (!mounted) return;
    setState(() => _speechAvailable = available);

    if (available && widget.autoStartDictation && !_isListening) {
      await _toggleListening();
    }
  }

  Future<void> _toggleListening() async {
    if (!_speechAvailable) {
      await _initSpeech();
      if (!_speechAvailable) return;
    }

    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    _textBeforeDictation = _textCtrl.text.trim();
    setState(() => _isListening = true);

    final locale = S(ref.read(appLanguageProvider)).speechLocale;
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: locale,
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
      onResult: (result) {
        if (!mounted) return;
        final spoken = result.recognizedWords.trim();
        final combined = _textBeforeDictation.isEmpty
            ? spoken
            : '$_textBeforeDictation $spoken';

        _textCtrl.value = TextEditingValue(
          text: combined,
          selection: TextSelection.collapsed(offset: combined.length),
        );
      },
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (picked == null) return;

    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, 'diary_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final ext =
        p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}$ext';
    final savedFile =
        await File(picked.path).copy(p.join(photosDir.path, fileName));

    if (!mounted) return;
    setState(() {
      _photoPaths.add(savedFile.path);
      _selectedPhotoIndex = _photoPaths.length - 1;
    });
  }

  void _removePhoto(int index) {
    final path = rawPhotoPath(_photoPaths[index]);
    setState(() {
      _photoPaths.removeAt(index);
      if (_selectedPhotoIndex == index) {
        _selectedPhotoIndex = null;
      } else if (_selectedPhotoIndex != null && _selectedPhotoIndex! > index) {
        _selectedPhotoIndex = _selectedPhotoIndex! - 1;
      }
    });
    final file = File(path);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  void _toggleSelectedPhotoHidden() {
    final idx = _selectedPhotoIndex;
    if (idx == null || idx < 0 || idx >= _photoPaths.length) return;
    setState(() {
      _photoPaths[idx] = toggleHiddenPhotoPath(_photoPaths[idx]);
    });
  }

  void _saveEntry() {
    if (_isListening) _speech.stop();

    final text = _textCtrl.text.trim();
    if (text.isEmpty && _photoPaths.isEmpty) return;

    final s = S(ref.read(appLanguageProvider));
    Navigator.pop(context);

    ref.read(diaryControllerProvider.notifier).createEntry(
          date: _entryDate,
          rawText: text.isEmpty ? s.photoNoCaption : text,
          photoPaths: List<String>.from(_photoPaths),
        );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final s = ref.s;
    final selectedPhotoHidden = _selectedPhotoIndex != null &&
        _selectedPhotoIndex! < _photoPaths.length &&
        isHiddenPhotoPath(_photoPaths[_selectedPhotoIndex!]);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        s.entryFor(_entryDate),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_isListening) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.danger.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            s.listening,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: palette.danger,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon:
                        Icon(Icons.close_rounded, color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _textCtrl,
                autofocus: !widget.autoStartDictation,
                maxLines: 5,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 15,
                  height: 1.45,
                ),
                contextMenuBuilder: (context, editableTextState) {
                  final items =
                      List<ContextMenuButtonItem>.from(
                          editableTextState.contextMenuButtonItems);
                  final sel = _textCtrl.selection;
                  if (sel.isValid && sel.start != sel.end) {
                    items.insert(
                      0,
                      ContextMenuButtonItem(
                        label: s.hideAction,
                        onPressed: () {
                          wrapSelectionWithSpoiler(_textCtrl);
                          editableTextState.hideToolbar();
                        },
                      ),
                    );
                  }
                  return AdaptiveTextSelectionToolbar.buttonItems(
                    anchors: editableTextState.contextMenuAnchors,
                    buttonItems: items,
                  );
                },
                decoration: InputDecoration(
                  hintText: s.entryHint,
                  hintStyle: TextStyle(color: palette.textSecondary),
                  filled: true,
                  fillColor: palette.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: palette.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: palette.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color:
                          _isListening ? palette.danger : palette.accentCoral,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SpoilerText(
                s.privacyHint,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              if (_hasTextSelection || _selectedPhotoIndex != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_hasTextSelection)
                      ActionChip(
                        onPressed: () => wrapSelectionWithSpoiler(_textCtrl),
                        backgroundColor: palette.moodBg,
                        side: BorderSide(
                          color: palette.accentCoral.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        avatar: Icon(
                          Icons.visibility_off_outlined,
                          size: 16,
                          color: palette.accentCoral,
                        ),
                        label: Text(
                          s.hideAction,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: palette.moodText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (_selectedPhotoIndex != null)
                      ActionChip(
                        onPressed: _toggleSelectedPhotoHidden,
                        backgroundColor: palette.moodBg,
                        side: BorderSide(
                          color: palette.accentCoral.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        avatar: Icon(
                          selectedPhotoHidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 16,
                          color: palette.accentCoral,
                        ),
                        label: Text(
                          selectedPhotoHidden ? s.showPhoto : s.hidePhoto,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: palette.moodText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (_photoPaths.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 78,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _photoPaths.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final stored = _photoPaths[index];
                      final isHidden = isHiddenPhotoPath(stored);
                      final isSelected = _selectedPhotoIndex == index;
                      final thumb = Image.file(
                        File(rawPhotoPath(stored)),
                        width: 78,
                        height: 78,
                        fit: BoxFit.cover,
                      );

                      return GestureDetector(
                        onTap: () => setState(() {
                          _selectedPhotoIndex = isSelected ? null : index;
                        }),
                        child: Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? palette.accentCoral
                                  : Colors.transparent,
                              width: 2.2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                isHidden
                                    ? ImageFiltered(
                                        imageFilter: ImageFilter.blur(
                                          sigmaX: 12,
                                          sigmaY: 12,
                                        ),
                                        child: thumb,
                                      )
                                    : thumb,
                                if (isHidden)
                                  Container(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.visibility_off_outlined,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () => _removePhoto(index),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  _toolButton(
                    palette,
                    icon: _isListening
                        ? Icons.stop_rounded
                        : Icons.mic_none_rounded,
                    color: _isListening ? palette.danger : palette.accentCoral,
                    activeBg: _isListening
                        ? palette.danger.withValues(alpha: 0.16)
                        : null,
                    activeBorder: _isListening ? palette.danger : null,
                    tooltip: 'Голосовой ввод',
                    onTap: _toggleListening,
                  ),
                  const SizedBox(width: 8),
                  _toolButton(
                    palette,
                    icon: Icons.photo_library_outlined,
                    color: palette.textSecondary,
                    tooltip: 'Галерея',
                    onTap: () => _pickPhoto(ImageSource.gallery),
                  ),
                  const SizedBox(width: 8),
                  _toolButton(
                    palette,
                    icon: Icons.camera_alt_outlined,
                    color: palette.textSecondary,
                    tooltip: 'Камера',
                    onTap: () => _pickPhoto(ImageSource.camera),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _saveEntry,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.accentCoral,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.save,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolButton(
    AppPalette palette, {
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
    Color? activeBg,
    Color? activeBorder,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: activeBg ?? palette.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: activeBorder ?? palette.cardBorder),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
      ),
    );
  }
}
