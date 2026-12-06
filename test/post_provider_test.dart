import 'package:flutter_test/flutter_test.dart';

import 'package:guildhall/models/dungeon_post.dart';
import 'package:guildhall/models/role.dart';
import 'package:guildhall/providers/post_provider.dart';

DungeonPost _post({Map<String, Role> signUps = const {'org': Role.tank}}) =>
    DungeonPost(
      id: 'p1',
      dungeonId: 'deadmines',
      organizerId: 'org',
      dateTime: DateTime(2030),
      signUps: signUps,
    );

void main() {
  group('PostProvider', () {
    test('signUp adds a member to an open role', () {
      final posts = PostProvider([_post()]);
      expect(posts.signUp('p1', 'healer1', Role.healer), isTrue);
      expect(posts.byId('p1')!.signUps['healer1'], Role.healer);
    });

    test('signUp refuses a role that is already full', () {
      final posts = PostProvider([_post()]);
      // The organizer already fills the only tank slot.
      expect(posts.signUp('p1', 'tank2', Role.tank), isFalse);
      expect(posts.byId('p1')!.hasMember('tank2'), isFalse);
    });

    test('the organizer cannot leave their own run', () {
      final posts = PostProvider([_post()]);
      expect(posts.leave('p1', 'org'), isFalse);
      expect(posts.byId('p1')!.hasMember('org'), isTrue);
    });

    test('cancelled runs drop off the board', () {
      final posts = PostProvider([_post()]);
      posts.setStatus('p1', PostStatus.cancelled);
      expect(posts.upcoming, isEmpty);
    });

    test('removing a character cancels the runs they organize', () {
      final posts = PostProvider([_post()]);
      posts.removeCharacterEverywhere('org');
      expect(posts.byId('p1')!.status, PostStatus.cancelled);
    });
  });
}
