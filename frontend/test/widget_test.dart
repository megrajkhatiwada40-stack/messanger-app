import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:frontend/data/api_service.dart';
import 'package:frontend/data/models/story.dart';
import 'package:frontend/presentation/providers/story_provider.dart';
import 'package:frontend/presentation/screens/story_viewer_screen.dart';
import 'package:frontend/presentation/widgets/stories_row.dart';

class _FakeStoryProvider extends StoryProvider {
  _FakeStoryProvider() : super(ApiService());
  @override Future<void> loadFeed() async {}
}

void main() {
  test('dummy', () {
    expect(1+1, 2);
  });

  StoryFeedItem friend({int id = 1, int authorId = 2, String username = 'alice', String content = 'hello', String type = 'TEXT'}) => StoryFeedItem(
    id: id,
    type: type,
    content: content,
    createdAt: DateTime.now(),
    expiresAt: DateTime.now().add(const Duration(hours: 24)),
    authorId: authorId,
    authorUsername: username,
    isMine: false,
    viewed: false,
    viewsCount: 0,
    viewers: [],
  );

  testWidgets('tapping a friend story opens viewer, not compose sheet', (tester) async {
    final sp = _FakeStoryProvider()..feed = [friend()];
    await tester.pumpWidget(
      ChangeNotifierProvider<StoryProvider>.value(
        value: sp,
        child: const MaterialApp(home: Scaffold(body: StoriesRow())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('alice'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryViewerScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('viewer arrows navigate between stories and hide at ends', (tester) async {
    final sp = _FakeStoryProvider();
    final items = [friend(id: 1, content: 'first'), friend(id: 2, username: 'bob', content: 'second')];
    await tester.pumpWidget(
      ChangeNotifierProvider<StoryProvider>.value(
        value: sp,
        child: MaterialApp(home: StoryViewerScreen(items: items, initialIndex: 0)),
      ),
    );
    await tester.pump();
    expect(find.text('first'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsWidgets);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(find.text('second'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsWidgets);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    expect(find.text('first'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
  });

  testWidgets('multiple stories of one author then auto-advance to next user', (tester) async {
    final sp = _FakeStoryProvider();
    final items = [
      friend(id: 1, authorId: 2, username: 'alice', content: 'a1'),
      friend(id: 2, authorId: 2, username: 'alice', content: 'a2'),
      friend(id: 3, authorId: 3, username: 'bob', content: 'b1'),
    ];
    await tester.pumpWidget(
      ChangeNotifierProvider<StoryProvider>.value(
        value: sp,
        child: MaterialApp(home: StoryViewerScreen(items: items, initialIndex: 0)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('a1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('a2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('b1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('b1'), findsNothing);
  });
}