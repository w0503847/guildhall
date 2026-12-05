import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/guild_repository.dart';
import '../models/dungeon_post.dart';
import '../models/role.dart';

/// Holds dungeon posts and handles sign-ups.
///
/// The in-memory list is the source of truth for the UI, so screens update
/// instantly. Each change is then written to the database in the background
/// (when a repository is attached).
class PostProvider extends ChangeNotifier {
  /// In-memory only: used by tests and as a fallback if the database fails.
  PostProvider([List<DungeonPost>? initial])
      : _posts = [...?initial],
        _repository = null,
        _isLoading = false;

  /// Backed by SQLite. Call [load] once after creating it.
  PostProvider.persistent(GuildRepository repository)
      : _posts = [],
        _repository = repository,
        _isLoading = true;

  final List<DungeonPost> _posts;
  final GuildRepository? _repository;
  bool _isLoading;

  bool get isLoading => _isLoading;

  /// Reads all posts (with sign-ups) from the database.
  Future<void> load() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      _posts
        ..clear()
        ..addAll(await repository.loadPosts());
    } catch (e) {
      debugPrint('Could not load posts: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Runs a database write without making the UI wait for it.
  void _persist(Future<void> Function(GuildRepository repository) write) {
    final repository = _repository;
    if (repository == null) return;
    unawaited(write(repository).catchError(
      (Object e) => debugPrint('Could not save post: $e'),
    ));
  }

  /// Open posts, soonest first.
  List<DungeonPost> get upcoming => _posts
      .where((p) => p.status == PostStatus.open)
      .toList()
    ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  /// Simple unique id for new posts.
  static String newId() => 'p${DateTime.now().microsecondsSinceEpoch}';

  DungeonPost? byId(String id) {
    for (final post in _posts) {
      if (post.id == id) return post;
    }
    return null;
  }

  void _replace(DungeonPost updated) {
    final index = _posts.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;
    _posts[index] = updated;
    notifyListeners();
    _persist((repository) => repository.updatePost(updated));
  }

  void add(DungeonPost post) {
    _posts.add(post);
    notifyListeners();
    _persist((repository) => repository.insertPost(post));
  }

  void update(DungeonPost post) => _replace(post);

  /// Marks a run completed or cancelled; it then leaves the board.
  void setStatus(String postId, PostStatus status) {
    final post = byId(postId);
    if (post == null) return;
    _replace(post.copyWith(status: status));
  }

  /// Adds [characterId] to the party as [role].
  /// Returns false if the post is missing, they're already in, or the role is full.
  bool signUp(String postId, String characterId, Role role) {
    final post = byId(postId);
    if (post == null || post.hasMember(characterId)) return false;
    if (post.filledCount(role) >= post.neededCount(role)) return false;

    _replace(post.copyWith(signUps: {...post.signUps, characterId: role}));
    return true;
  }

  /// Removes [characterId] from the party. The organizer can't leave their
  /// own post (they would cancel it instead), so this returns false for them.
  bool leave(String postId, String characterId) {
    final post = byId(postId);
    if (post == null || post.organizerId == characterId) return false;

    final updated = {...post.signUps}..remove(characterId);
    _replace(post.copyWith(signUps: updated));
    return true;
  }

  /// Called when a character is deleted from the roster: removes their
  /// sign-ups and cancels any post they were organizing.
  void removeCharacterEverywhere(String characterId) {
    for (var i = 0; i < _posts.length; i++) {
      final post = _posts[i];
      DungeonPost? changed;
      if (post.organizerId == characterId) {
        changed = post.copyWith(status: PostStatus.cancelled);
      } else if (post.hasMember(characterId)) {
        changed = post.copyWith(
          signUps: {...post.signUps}..remove(characterId),
        );
      }
      if (changed != null) {
        _posts[i] = changed;
        final toSave = changed;
        _persist((repository) => repository.updatePost(toSave));
      }
    }
    notifyListeners();
  }
}
