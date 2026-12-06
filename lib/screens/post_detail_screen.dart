import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/suggest_members.dart';
import '../models/dungeon_post.dart';
import '../providers/dungeon_provider.dart';
import '../providers/post_provider.dart';
import '../providers/roster_provider.dart';
import '../utils/formatters.dart';
import '../widgets/party_slots.dart';
import '../widgets/section_header.dart';
import '../widgets/suggestion_tile.dart';
import 'post_form_screen.dart';

/// Full view of one post: details, party slots and suggested members.
///
/// Takes a post id rather than a post object, and looks the post up with
/// context.watch, so the screen rebuilds whenever someone joins or leaves.
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    this.embedded = false,
    this.onClosed,
  });

  final String postId;

  /// True when shown as the right-hand pane of the Board on wide screens,
  /// rather than as its own screen.
  final bool embedded;

  /// Called instead of leaving the screen after a run is completed or
  /// cancelled. Used in embedded mode, where there's no screen to pop.
  final VoidCallback? onClosed;

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Marks the run completed or cancelled (cancelling asks first), then
  /// returns to the board, since the run no longer appears there.
  Future<void> _changeStatus(
      BuildContext context, DungeonPost post, PostStatus status) async {
    // Grab these before any await so we don't use a stale context.
    final posts = context.read<PostProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (status == PostStatus.cancelled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cancel this run?'),
          content: const Text('It will be removed from the board.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cancel run'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    posts.setStatus(post.id, status);
    final closed = onClosed;
    if (closed != null) {
      closed();
    } else {
      navigator.pop();
    }
    messenger.showSnackBar(SnackBar(
      content: Text(status == PostStatus.completed
          ? 'Run marked as completed'
          : 'Run cancelled'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final post = context.watch<PostProvider>().byId(postId);
    if (post == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This post no longer exists.')),
      );
    }

    final dungeon = context.watch<DungeonProvider>().byId(post.dungeonId);
    final roster = context.watch<RosterProvider>();
    final organizer = roster.byId(post.organizerId);
    final suggestions = dungeon == null
        ? const <Suggestion>[]
        : suggestMembers(post: post, dungeon: dungeon, roster: roster.characters);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        // In the side pane there's nothing to go back to.
        automaticallyImplyLeading: !embedded,
        title: Text(dungeon?.name ?? 'Dungeon run'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit run',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PostFormScreen(existing: post),
              ),
            ),
          ),
          PopupMenuButton<PostStatus>(
            tooltip: 'More',
            onSelected: (status) => _changeStatus(context, post, status),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: PostStatus.completed,
                child: Text('Mark completed'),
              ),
              PopupMenuItem(
                value: PostStatus.cancelled,
                child: Text('Cancel run'),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        // Keeps the content readable on wide tablet screens.
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(formatPostTime(post.dateTime), style: textTheme.titleLarge),
              const SizedBox(height: 4),
              if (dungeon != null)
                Text('${dungeon.zone} · Levels ${dungeon.levelRange}'),
              Text('Organized by ${organizer?.name ?? 'Unknown'}'),
              if (post.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(post.notes),
              ],
              if (post.gearWants.isNotEmpty) ...[
                const SectionHeader('GEAR WANTED'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in post.gearWants)
                      Chip(
                        avatar: const Icon(Icons.star_outline, size: 18),
                        label: Text(item),
                      ),
                  ],
                ),
              ],
              SectionHeader(
                  'PARTY (${post.signUps.length}/${post.totalSlots})'),
              PartySlots(
                post: post,
                lookup: roster.byId,
                onLeave: (characterId) {
                  final name = roster.byId(characterId)?.name ?? 'Member';
                  context.read<PostProvider>().leave(post.id, characterId);
                  _showMessage(context, '$name left the party');
                },
              ),
              const SectionHeader('SUGGESTED MEMBERS'),
              if (post.isFull)
                const Text('The party is full.')
              else if (suggestions.isEmpty)
                const Text(
                    'No guild characters are in range for the open roles.')
              else
                for (final s in suggestions)
                  SuggestionTile(
                    suggestion: s,
                    onInvite: () {
                      final added = context
                          .read<PostProvider>()
                          .signUp(post.id, s.character.id, s.role);
                      _showMessage(
                        context,
                        added
                            ? '${s.character.name} joined as ${s.role.label}'
                            : 'That slot was just filled',
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
