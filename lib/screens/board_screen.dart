import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/dungeon_provider.dart';
import '../providers/post_provider.dart';
import '../providers/roster_provider.dart';
import '../widgets/post_card.dart';
import 'post_detail_screen.dart';
import 'post_form_screen.dart';

/// Tab 1: upcoming dungeon runs, soonest first.
class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final postProvider = context.watch<PostProvider>();
    final posts = postProvider.upcoming;
    final dungeons = context.watch<DungeonProvider>();
    final roster = context.watch<RosterProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Dungeon Board')),
      floatingActionButton: FloatingActionButton.extended(
        // Each tab's FAB needs its own hero tag: both tabs stay alive in
        // the IndexedStack, and duplicate tags break page transitions.
        heroTag: 'board-fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PostFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New run'),
      ),
      body: postProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : posts.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No runs planned yet.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              // Bottom padding so the FAB never covers the last card.
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
              itemCount: posts.length,
              itemBuilder: (context, i) {
                final post = posts[i];
                return PostCard(
                  post: post,
                  dungeon: dungeons.byId(post.dungeonId),
                  organizer: roster.byId(post.organizerId),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PostDetailScreen(postId: post.id),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
