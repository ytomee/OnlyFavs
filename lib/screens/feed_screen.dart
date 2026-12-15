import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/profile_post_card.dart';
import 'post_comments_screen.dart';
import 'post_list_state.dart';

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
  final ValueChanged<AppTab> onTabSelected;
  final bool isActive;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen>
    with PostListState<FeedScreen> {
  String? _error;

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

  Future<void> _loadPosts() {
    setState(() {
      isLoadingPosts = true;
      _error = null;
    });
    return loadLatestPosts(
      () => postService.getForYouPosts(sessionUserId: sessionUserId),
      (result) {
        final error = result.error;
        setState(() {
          isLoadingPosts = false;
          _error = error;
          if (error == null) posts = result.posts;
        });
        if (posts.isNotEmpty && error != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error)));
        }
      },
    );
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
          activeTab: AppTab.feed,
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
