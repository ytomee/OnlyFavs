import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../services/post_service.dart';

mixin PostListState<T extends StatefulWidget> on State<T> {
  int get sessionUserId;
  PostService get postService;

  List<ProfilePost> posts = const [];
  bool isLoadingPosts = true;
  Map<int, Future<void>> _pendingLikes = {};
  int _loadRequest = 0;

  void resetPosts() {
    posts = const [];
    _pendingLikes = {};
  }

  Future<void> loadLatestPosts<R>(
    Future<R> Function() fetch,
    void Function(R) apply,
  ) async {
    final request = ++_loadRequest;
    await Future.wait(_pendingLikes.values);
    if (!mounted || request != _loadRequest) return;
    final result = await fetch();
    if (mounted && request == _loadRequest) apply(result);
  }

  VoidCallback? likeAction(ProfilePost post) {
    final postId = post.id;
    if (isLoadingPosts || postId == null || _pendingLikes.containsKey(postId)) {
      return null;
    }
    return () {
      if (isLoadingPosts || _pendingLikes.containsKey(postId)) return;
      final request = _saveLike(post, postId);
      setState(() {
        _pendingLikes[postId] = request;
      });
    };
  }

  Future<void> _saveLike(ProfilePost post, int postId) async {
    final pendingLikes = _pendingLikes;
    final result = await postService.setLike(
      sessionUserId: sessionUserId,
      postId: postId,
      desiredLike: !post.isLikedByMe,
      likesCount: post.likesCount,
      isLikedByMe: post.isLikedByMe,
    );
    if (!mounted || !identical(pendingLikes, _pendingLikes)) return;

    final success = result['success'] == true;
    setState(() {
      pendingLikes.remove(postId);
      if (success) {
        posts = [
          for (final item in posts)
            if (item.id == postId)
              item.withLike(
                likesCount: result['likesCount'] as int,
                isLikedByMe: result['isLikedByMe'] as bool,
              )
            else
              item,
        ];
      }
    });
    if (!success) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result['message'] as String)));
    }
  }
}
