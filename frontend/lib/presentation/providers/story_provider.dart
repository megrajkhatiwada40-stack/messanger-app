import 'package:flutter/foundation.dart';
import '../../data/api_service.dart';
import '../../data/models/story.dart';

class StoryProvider extends ChangeNotifier {
  final ApiService api;
  StoryProvider(this.api);

  List<StoryFeedItem> feed = [];
  bool loading = false;
  String? lastError;

  StoryFeedItem? get mine => feed.where((f) => f.isMine).firstOrNull;
  List<StoryFeedItem> get friends => feed.where((f) => !f.isMine).toList();

  Future<void> loadFeed() async {
    loading = true;
    notifyListeners();
    try {
      feed = await api.getStoryFeed();
      lastError = null;
    } catch (e) {
      lastError = 'Could not load stories';
    }
    loading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> createStory(String content) async {
    try {
      final r = await api.createStory(content);
      lastError = null;
      return r;
    } catch (e) {
      lastError = 'Could not post story';
      return null;
    }
  }

  Future<Map<String, dynamic>?> createStoryMedia(Uint8List bytes, String filename, String type) async {
    try {
      final r = await api.createStoryMedia(bytes, filename, type);
      lastError = null;
      return r;
    } catch (e) {
      lastError = 'Could not post story';
      return null;
    }
  }

  Future<void> viewStory(int id) async {
    try {
      await api.viewStory(id);
      for (final f in feed) {
        if (!f.isMine && f.id == id) {
          f.viewed = true;
        }
      }
      notifyListeners();
    } catch (e) {
      // ignore — viewer shouldn't block on a failed read receipt
    }
  }

  Future<bool> deleteStory(int id) async {
    try {
      await api.deleteStory(id);
      lastError = null;
      return true;
    } catch (e) {
      lastError = 'Could not delete story';
      return false;
    }
  }
}
