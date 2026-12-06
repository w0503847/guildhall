import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/dungeon_post.dart';
import '../providers/dungeon_provider.dart';
import '../providers/post_provider.dart';
import '../providers/roster_provider.dart';
import '../widgets/post_card.dart';
import 'post_detail_screen.dart';
import 'post_form_screen.dart';

/// Tab 1: upcoming dungeon runs, soonest first.
///
/// Phones (narrow screens): tapping a run opens Post Detail as a new screen.
/// Tablets in landscape and desktop windows (wide screens): the list and the
/// selected run's details sit side by side, so no screen change is needed.
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key});

  /// Material 3's "expanded" window size class starts at 840dp.
  static const double twoPaneBreakpoint = 840;

  /// Width of the run list in two-pane mode.
  static const double listPaneWidth = 380;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  /// The run shown in the right-hand pane (two-pane mode only).
  String? _selectedPostId;

  void _openPost(String postId, {required bool twoPane}) {
    if (twoPane) {
      setState(() => _selectedPostId = postId);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PostDetailScreen(postId: postId)),
      );
    }
  }

  /// The run to show on the right: the one the user picked if it's still on
  /// the board, otherwise the first run, so the pane is never blank when
  /// there are runs.
  String? _effectiveSelection(List<DungeonPost> posts) {
    if (posts.any((p) => p.id == _selectedPostId)) return _selectedPostId;
    return posts.isEmpty ? null : posts.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final postProvider = context.watch<PostProvider>();
    final posts = postProvider.upcoming;
    final dungeons = context.watch<DungeonProvider>();
    final roster = context.watch<RosterProvider>();

    Widget buildList({required bool twoPane, String? selectedId}) {
      if (posts.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('No runs planned yet.', textAlign: TextAlign.center),
          ),
        );
      }
      return ListView.builder(
        // Bottom padding so the FAB never covers the last card.
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
        itemCount: posts.length,
        itemBuilder: (context, i) {
          final post = posts[i];
          return PostCard(
            post: post,
            dungeon: dungeons.byId(post.dungeonId),
            organizer: roster.byId(post.organizerId),
            selected: post.id == selectedId,
            onTap: () => _openPost(post.id, twoPane: twoPane),
          );
        },
      );
    }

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
          // LayoutBuilder gives the space this widget actually has, so the
          // layout also switches when a desktop window is resized.
          : LayoutBuilder(
              builder: (context, constraints) {
                final twoPane =
                    constraints.maxWidth >= BoardScreen.twoPaneBreakpoint;
                if (!twoPane || posts.isEmpty) {
                  return buildList(twoPane: twoPane);
                }

                final selectedId = _effectiveSelection(posts)!;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: BoardScreen.listPaneWidth,
                      child: buildList(twoPane: true, selectedId: selectedId),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: PostDetailScreen(
                        // A new key per run resets the pane's scroll position.
                        key: ValueKey(selectedId),
                        postId: selectedId,
                        embedded: true,
                        // Completed/cancelled runs leave the board, so the
                        // pane moves on to the next run.
                        onClosed: () => setState(() => _selectedPostId = null),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
