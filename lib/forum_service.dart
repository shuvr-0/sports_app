import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class ForumPost {
  final String id;
  final String author;
  final String content;
  final DateTime timestamp;
  final int likes;
  final String? matchId;

  ForumPost({
    required this.id,
    required this.author,
    required this.content,
    required this.timestamp,
    this.likes = 0,
    this.matchId,
  });

  factory ForumPost.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ForumPost(
      id: doc.id,
      author: data['author'] ?? 'Anonymous',
      content: data['content'] ?? '',
      timestamp: data['timestamp'] != null 
          ? (data['timestamp'] as Timestamp).toDate() 
          : DateTime.now(),
      likes: data['likes'] ?? 0,
      matchId: data['matchId'],
    );
  }
}

abstract class ForumService {
  Stream<List<ForumPost>> getPosts({String? matchId});
  Future<void> addPost(String author, String content, {String? matchId});

  static ForumService? _instance;

  static ForumService getInstance() {
    if (_instance != null) return _instance!;

    try {
      // Check if Firebase is initialized
      FirebaseFirestore.instance;
      _instance = FirestoreForumService();
      return _instance!;
    } catch (_) {
      debugPrint('[FORUM_SERVICE] Falling back to Mock service (Firebase not initialized)');
      _instance = MockForumService();
      return _instance!;
    }
  }
}

class FirestoreForumService implements ForumService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  @override
  Stream<List<ForumPost>> getPosts({String? matchId}) {
    Query query = _db.collection('posts');
    if (matchId != null) {
      query = query.where('matchId', isEqualTo: matchId);
    }
    return query
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => ForumPost.fromFirestore(doc)).toList());
  }

  @override
  Future<void> addPost(String author, String content, {String? matchId}) async {
    try {
      await _db.collection('posts').add({
        'author': author,
        'content': content,
        'timestamp': FieldValue.serverTimestamp(),
        'likes': 0,
        'matchId': matchId,
      });
    } catch (e) {
      debugPrint('[API_ERROR] Failed to add post: $e');
    }
  }
}

class MockForumService implements ForumService {
  final List<ForumPost> _mockPosts = [
    ForumPost(
      id: 'm1',
      author: 'Admin',
      content: 'Welcome to the match discussion!',
      timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
    ),
    ForumPost(
      id: 'm2',
      author: 'SportsFan99',
      content: 'What a play! That dunk was insane.',
      timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
      matchId: '1',
    ),
  ];

  final Map<String, StreamController<List<ForumPost>>> _controllers = {};

  StreamController<List<ForumPost>> _getController(String? matchId) {
    final key = matchId ?? 'global';
    if (!_controllers.containsKey(key)) {
      _controllers[key] = StreamController<List<ForumPost>>.broadcast();
    }
    return _controllers[key]!;
  }

  @override
  Stream<List<ForumPost>> getPosts({String? matchId}) {
    final controller = _getController(matchId);
    
    void emit() {
      if (!controller.isClosed) {
        final posts = _mockPosts.reversed
            .where((p) => matchId == null || p.matchId == matchId)
            .toList();
        controller.add(posts);
      }
    }

    // Emit initial data immediately
    Timer(const Duration(milliseconds: 50), () => emit());
    
    return controller.stream;
  }

  void _notifyListeners(String? matchId) {
    // Notify both the specific match controller and the global controller
    if (matchId != null) {
      final matchController = _getController(matchId);
      if (!matchController.isClosed) {
        final matchPosts = _mockPosts.reversed
            .where((p) => p.matchId == matchId)
            .toList();
        matchController.add(matchPosts);
      }
    }
    
    final globalController = _getController(null);
    if (!globalController.isClosed) {
      final globalPosts = _mockPosts.reversed.toList();
      globalController.add(globalPosts);
    }
  }

  @override
  Future<void> addPost(String author, String content, {String? matchId}) async {
    final newPost = ForumPost(
      id: DateTime.now().toString(),
      author: author,
      content: content,
      timestamp: DateTime.now(),
      matchId: matchId,
    );
    _mockPosts.add(newPost);
    _notifyListeners(matchId);
  }
}
