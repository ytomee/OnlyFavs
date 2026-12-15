import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/profile_post_card.dart';
import 'post_comments_screen.dart';
import 'post_list_likes.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.sessionUserId,
    required this.postService,
    required this.onTabSelected,
    required this.isActive,
  });

  final int sessionUserId;
  final PostService postService;
  final ValueChanged<int> onTabSelected;
  final bool isActive;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen>
    with PostListLikes<FeedScreen> {
  String? _error;
  int _loadRequest = 0;

  @override
  int get sessionUserId => widget.sessionUserId;

  @override
  PostService get postService => widget.postService;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionUserId != sessionUserId) {
      resetPosts();
      _loadPosts();
    }
  }

  Future<void> _loadPosts() async {
    final request = ++_loadRequest;
    setState(() {
      isLoadingPosts = true;
      _error = null;
    });
    await waitForPendingLikes();
    if (!mounted || request != _loadRequest) return;

    final result = await postService.getForYouPosts(
      sessionUserId: sessionUserId,
    );
    if (!mounted || request != _loadRequest) return;
    setState(() {
      isLoadingPosts = false;
      if (result['success'] == true) {
        posts = result['posts'] as List<ProfilePost>;
      } else {
        _error = result['message'] as String;
      }
    });
    final error = _error;
    if (posts.isNotEmpty && error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _openComments(ProfilePost post) async {
    final userId = sessionUserId;
    final result = await Navigator.push<PostCommentsResult>(
      context,
      MaterialPageRoute(
        builder: (_) => PostCommentsScreen(
          post: post,
          sessionUserId: userId,
          postService: postService,
          onTabSelected: widget.onTabSelected,
          activeTab: AppNavBar.feedIndex,
        ),
      ),
    );
    if (!mounted ||
        result != PostCommentsResult.commentSent ||
        sessionUserId != userId) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Comentário publicado.')));
    await _loadPosts();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: RefreshIndicator(
          onRefresh: _loadPosts,
          child: CustomScrollView(
            key: PageStorageKey(('feed-scroll', sessionUserId)),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                sliver: posts.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: isLoadingPosts
                              ? const CircularProgressIndicator()
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      error ?? 'Ainda não há publicações.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppTheme.grey,
                                      ),
                                    ),
                                    if (error != null) ...[
                                      const SizedBox(height: 16),
                                      OutlinedButton(
                                        onPressed: _loadPosts,
                                        child: const Text('Tentar novamente'),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                      )
                    : SliverList.separated(
                        itemCount: posts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 24),
                        itemBuilder: (_, index) {
                          final post = posts[index];
                          return ProfilePostCard(
                            key: ValueKey((post.id, index)),
                            post: post,
                            sessionUserId: sessionUserId,
                            postService: postService,
                            isActive: widget.isActive,
                            onLikePressed: likeAction(post),
                            onCommentsPressed: () => _openComments(post),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
