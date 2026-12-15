import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../models/user_profile.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/profile_post_card.dart';
import '../widgets/relative_time_text.dart';

enum PostCommentsResult { commentSent, postPurchased }

class PostCommentsScreen extends StatefulWidget {
  const PostCommentsScreen({
    super.key,
    required this.post,
    this.profile,
    required this.sessionUserId,
    required this.postService,
    this.onTabSelected,
    this.activeTab = AppNavBar.profileIndex,
    this.title = 'Comentários',
  });

  final ProfilePost post;
  final UserProfile? profile;
  final int sessionUserId;
  final PostService postService;
  final ValueChanged<int>? onTabSelected;
  final int activeTab;
  final String title;

  @override
  State<PostCommentsScreen> createState() => _PostCommentsScreenState();
}

class _PostCommentsScreenState extends State<PostCommentsScreen> {
  final _comment = TextEditingController();
  bool _isSending = false;
  String? _sendError;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final postId = widget.post.id;
    final comment = _comment.text.trim();
    if (_isSending || postId == null || comment.isEmpty) return;

    setState(() {
      _isSending = true;
      _sendError = null;
    });
    FocusScope.of(context).unfocus();
    final result = await widget.postService.addComment(
      sessionUserId: widget.sessionUserId,
      postId: postId,
      comment: comment,
    );
    if (!mounted) return;
    if (result['success'] == true) {
      Navigator.pop(context, PostCommentsResult.commentSent);
      return;
    }

    setState(() {
      _isSending = false;
      _sendError = result['message'] as String;
    });
  }

  Widget _commentTile(PostComment comment) {
    final createdOn = comment.createdOn;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: comment.isAuthor ? AppTheme.lightRed : AppTheme.fieldBackground,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  comment.name.isEmpty ? 'Utilizador' : comment.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (createdOn != null) RelativeTimeText(createdOn),
                if (comment.isAuthor)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      child: Text(
                        'Autor',
                        style: TextStyle(
                          color: AppTheme.primaryRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (comment.content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(comment.content, style: const TextStyle(fontSize: 16)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final comments = post.comments;
    final count = comments.length;
    final onTabSelected = widget.onTabSelected;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: PopScope<PostCommentsResult>(
        canPop: !_isSending,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    itemCount: count + 2,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return AbsorbPointer(
                          absorbing: _isSending,
                          child: ProfilePostCard.preview(
                            post: post,
                            profile: widget.profile,
                            sessionUserId: widget.sessionUserId,
                            postService: widget.postService,
                            onPurchased: () => Navigator.pop(
                              context,
                              PostCommentsResult.postPurchased,
                            ),
                          ),
                        );
                      }
                      if (index == 1) {
                        return Text(
                          switch (count) {
                            0 => 'Ainda não há comentários, sê o primeiro a comentar.',
                            1 => '1 comentário',
                            _ => '$count comentários',
                          },
                          textAlign: count == 0 ? TextAlign.center : null,
                          style: const TextStyle(
                            color: AppTheme.grey,
                            fontSize: 16,
                          ),
                        );
                      }
                      return _commentTile(comments[index - 2]);
                    },
                    separatorBuilder: (_, index) =>
                        SizedBox(height: index == 0 ? 24 : 12),
                  ),
                ),
                if (post.id != null) _buildComposer(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: onTabSelected == null
          ? null
          : AppNavBar(
              currentIndex: widget.activeTab,
              onTap: _isSending
                  ? null
                  : (index) {
                      if (_isSending) return;
                      Navigator.pop(context);
                      onTabSelected(index);
                    },
            ),
    );
  }

  Widget _buildComposer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _comment,
              readOnly: _isSending,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendComment(),
              decoration: InputDecoration(
                hintText: 'Escreve um comentário…',
                errorText: _sendError,
                errorMaxLines: 3,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _comment,
            builder: (context, value, _) => IconButton.filled(
              onPressed: _isSending || value.text.trim().isEmpty
                  ? null
                  : _sendComment,
              tooltip: 'Enviar comentário',
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.primaryRed,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(FluentIcons.arrow_up_24_regular),
            ),
          ),
        ],
      ),
    );
  }
}
