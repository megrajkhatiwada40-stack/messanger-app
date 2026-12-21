import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/story_provider.dart';

Future<bool> showStoryComposeSheet(BuildContext context) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => const _StoryComposeSheet(),
  );
  return result ?? false;
}

class _StoryComposeSheet extends StatefulWidget {
  const _StoryComposeSheet();
  @override State<_StoryComposeSheet> createState() => _StoryComposeSheetState();
}

class _StoryComposeSheetState extends State<_StoryComposeSheet> {
  final controller = TextEditingController();
  XFile? _media;
  String? _mediaType; // 'IMAGE' | 'VIDEO'
  bool _chooseSource = true;
  bool _posting = false;

  @override void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _pick(String type) async {
    final picker = ImagePicker();
    final picked = type == 'IMAGE'
        ? await picker.pickImage(source: ImageSource.gallery)
        : await picker.pickVideo(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      _media = picked;
      _mediaType = type;
      _chooseSource = false;
    });
  }

  void _backToSource() {
    setState(() {
      _media = null;
      _mediaType = null;
      _chooseSource = true;
    });
  }

  Future<void> _postMedia() async {
    final media = _media;
    if (media == null || _posting) return;
    setState(() => _posting = true);
    final sp = context.read<StoryProvider>();
    try {
      final bytes = await media.readAsBytes();
      final ok = await sp.createStoryMedia(bytes, media.name, _mediaType!);
      if (ok != null) {
        if (mounted) Navigator.pop(context, true);
      } else if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(sp.lastError ?? 'Could not post story')));
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _postText() async {
    if (_posting) return;
    setState(() => _posting = true);
    final sp = context.read<StoryProvider>();
    final ok = await sp.createStory(controller.text.trim());
    if (ok != null) {
      if (mounted) Navigator.pop(context, true);
    } else if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(sp.lastError ?? 'Could not post story')));
    }
    if (mounted) setState(() => _posting = false);
  }

  @override Widget build(BuildContext context) {
    final isTextEditor = !_chooseSource && _media == null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.sizeOf(context).height,
        decoration: BoxDecoration(
          gradient: isTextEditor
              ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFEDF0FA)])
              : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF312E81), Color(0xFF1E1B4B)]),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(child: _chooseSource ? _buildSourceChooser() : (_media == null ? _buildTextEditor() : _buildMediaEditor())),
      ),
    );
  }

  Widget _buildSourceChooser() {
    return Column(children: [
      const SizedBox(height: 16),
      const Text('Add to your story', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
      const SizedBox(height: 8),
      const Text('Choose what to share', style: TextStyle(color: Colors.white60, fontSize: 13)),
      const SizedBox(height: 28),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _sourceTile(Icons.text_fields, 'Text', Colors.white, () => setState(() => _chooseSource = false)),
        const SizedBox(width: 20),
        _sourceTile(Icons.photo_library_outlined, 'Photo', Colors.lightBlueAccent, () => _pick('IMAGE')),
        const SizedBox(width: 20),
        _sourceTile(Icons.videocam_outlined, 'Video', Colors.pinkAccent, () => _pick('VIDEO')),
      ]),
      const Spacer(),
      TextButton(onPressed: ()=> Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.white70))),
      const SizedBox(height: 16),
    ]);
  }

  Widget _sourceTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(children: [
        Container(width: 72, height: 72, decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(18)), child: Icon(icon, color: color, size: 32)),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
      ]),
    );
  }

  Widget _buildTextEditor() {
    return Column(children: [
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Stack(children: [
          const Center(child: Text('Add to your story', style: TextStyle(color: Color(0xFF312E81), fontWeight: FontWeight.w700, fontSize: 18))),
          Align(alignment: Alignment.centerRight, child: IconButton(icon: const Icon(Icons.close, color: Color(0xFF9AA3B5)), onPressed: ()=> Navigator.pop(context, false))),
        ]),
      ),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 500,
              maxLines: null,
              textAlign: TextAlign.center,
              textAlignVertical: TextAlignVertical.center,
              cursorColor: const Color(0xFF312E81),
              style: const TextStyle(color: Color(0xFF1E2440), fontSize: 22, fontWeight: FontWeight.w600, height: 1.4),
              decoration: const InputDecoration(
                hintText: 'Share something…',
                counterText: '',
                border: InputBorder.none,
                hintStyle: TextStyle(color: Color(0xFFB4BCCF)),
              ),
              onChanged: (_) => setState((){}),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${controller.text.length}/500', style: const TextStyle(color: Color(0xFF9AA3B5), fontSize: 12)),
          const Spacer(),
          TextButton(onPressed: ()=> Navigator.pop(context, false), child: const Text('Back', style: TextStyle(color: Color(0xFF9AA3B5)))),
          if (controller.text.trim().isNotEmpty)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF312E81),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 28),
                shape: const StadiumBorder(),
              ),
              onPressed: _posting ? null : _postText,
              child: Text(_posting ? 'Posting…' : 'Post'),
            ),
        ]),
      ),
    ]);
  }

  Widget _buildMediaEditor() {
    final media = _media;
    final isImage = _mediaType == 'IMAGE';
    return Column(children: [
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Stack(children: [
          const Center(child: Text('New story', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18))),
          Align(alignment: Alignment.centerRight, child: IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: ()=> Navigator.pop(context, false))),
        ]),
      ),
      Expanded(
        child: Center(
          child: media == null
              ? const CircularProgressIndicator(color: Colors.white)
              : Container(
                  margin: const EdgeInsets.all(24),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: Colors.black),
                  child: isImage
                      ? Image.file(File(media.path), fit: BoxFit.contain, width: double.infinity)
                      : Stack(fit: StackFit.expand, children: [
                          Container(color: Colors.black),
                          const Center(child: Icon(Icons.play_circle_outline, color: Colors.white70, size: 72)),
                        ]),
                ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton.icon(
            icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
            label: const Text('Change', style: TextStyle(color: Colors.white70)),
            onPressed: _posting ? null : _backToSource,
          ),
          const SizedBox(width: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF312E81),
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 28),
              shape: const StadiumBorder(),
            ),
            onPressed: _posting ? null : _postMedia,
            child: Text(_posting ? 'Posting…' : 'Post'),
          ),
        ]),
      ),
    ]);
  }
}