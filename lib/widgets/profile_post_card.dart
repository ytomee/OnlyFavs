import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../models/user_profile.dart';
import '../screens/post_video_screen.dart';
import '../screens/purchase_screen.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import 'post_view_observer.dart';
import 'primary_button.dart';
import 'profile_avatar.dart';
import 'relative_time_text.dart';
import 'reserved_post_content.dart';

class ProfilePostCard extends StatelessWidget {
  const ProfilePostCard({
    super.key,
    required this.post,
    this.profile,
    required this.sessionUserId,
    required this.postService,
    this.isActive = true,
    required this.onLikePressed,
    required this.onCommentsPressed,
    this.onPurchased,
  });

  const ProfilePostCard.preview({
    super.key,
    required this.post,
    this.profile,
    required this.sessionUserId,
    required this.postService,
    this.onPurchased,
  }) : isActive = true,
       onLikePressed = null,
       onCommentsPressed = null;

  final ProfilePost post;
  final UserProfile? profile;
  final int sessionUserId;
  final PostService postService;
  final bool isActive;
  final VoidCallback? onLikePressed;
  final VoidCallback? onCommentsPressed;
  final VoidCallback? onPurchased;

  @override
  Widget build(BuildContext context) {
    final profile = this.profile;
    final createdOn = post.createdOn;
    final profilePicture = post.profilePicture;
    final likesCount = post.likesCount;
    final commentCount = post.comments.length;
    final hasMedia = !post.isVisible || post.attachments.isNotEmpty;
    final postId = post.id;
    final price = post.purchasePrice;
    final actionStyle = TextButton.styleFrom(
      foregroundColor: AppTheme.black,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (profilePicture != null ||
            post.accountName.isNotEmpty ||
            createdOn != null) ...[
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (profilePicture != null)
                ProfileAvatar(image: profilePicture, size: 32),
              if (post.accountName.isNotEmpty)
                Text(
                  post.accountName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              if (createdOn != null) RelativeTimeText(createdOn),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (hasMedia) ...[
          if (post.isVisible)
            _PostGallery(attachments: post.attachments)
          else
            ReservedPostContent(
              profile: profile,
              fallbackAvatar: profile == null ? profilePicture : null,
              purchaseButton: profile == null || price == null || postId == null
                  ? null
                  : PrimaryButton(
                      text: 'Comprar post - ${formatPurchaseAmount(price)}',
                      onPressed: () async {
                        final purchased = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PurchaseScreen.post(
                              profile: profile,
                              amount: price,
                              sessionUserId: sessionUserId,
                              postId: postId,
                            ),
                          ),
                        );
                        if (context.mounted && purchased == true) {
                          onPurchased?.call();
                        }
                      },
                    ),
            ),
          if (post.description.isNotEmpty) const SizedBox(height: 12),
        ],
        if (post.description.isNotEmpty)
          Text(
            post.description,
            style: const TextStyle(fontSize: 16, height: 1.45),
          ),
        if (onCommentsPressed != null)
          Row(
            children: [
              Tooltip(
                message: post.isLikedByMe ? 'Retirar gosto' : 'Gostar',
                child: TextButton.icon(
                  onPressed: onLikePressed,
                  style: actionStyle,
                  icon: Icon(
                    post.isLikedByMe
                        ? FluentIcons.heart_24_filled
                        : FluentIcons.heart_24_regular,
                    color: post.isLikedByMe ? AppTheme.primaryRed : null,
                    size: 22,
                  ),
                  label: Text(
                    '$likesCount',
                    semanticsLabel: likesCount == 1
                        ? '1 gosto'
                        : '$likesCount gostos',
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onCommentsPressed,
                style: actionStyle,
                icon: const Icon(FluentIcons.comment_24_regular, size: 22),
                label: Text(
                  '$commentCount',
                  semanticsLabel: commentCount == 1
                      ? '1 comentário'
                      : '$commentCount comentários',
                ),
              ),
            ],
          ),
      ],
    );
    if (!post.isVisible || postId == null) return content;
    return PostViewObserver(
      key: ValueKey((sessionUserId, postId)),
      isActive: isActive,
      onViewed: () =>
          postService.markSeen(sessionUserId: sessionUserId, postId: postId),
      child: content,
    );
  }
}

class _PostGallery extends StatefulWidget {
  const _PostGallery({required this.attachments});

  final List<PostAttachment> attachments;

  @override
  State<_PostGallery> createState() => _PostGalleryState();
}

class _PostGalleryState extends State<_PostGallery> {
  final _pages = PageController(keepPage: false);
  int _currentPage = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _attachment(PostAttachment attachment) {
    const unavailable = ColoredBox(
      color: AppTheme.fieldBackground,
      child: Center(child: Text('Anexo indisponível.')),
    );
    final (:bytes, :type) = attachment.decoded;
    if (bytes == null) return unavailable;
    if (!type.startsWith('video/')) {
      return ColoredBox(
        color: AppTheme.fieldBackground,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => unavailable,
        ),
      );
    }
    return ColoredBox(
      color: const Color(0xFF202632),
      child: Center(
        child: IconButton.filledTonal(
          tooltip: 'Abrir vídeo',
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => PostVideoScreen(bytes: bytes, mimeType: type),
            ),
          ),
          icon: const Icon(FluentIcons.play_32_filled, size: 32),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.attachments.length;
    final currentPage = _currentPage.clamp(0, count - 1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: FutureBuilder<double?>(
        future: widget.attachments[currentPage].imageAspectRatio,
        builder: (context, snapshot) => AspectRatio(
          aspectRatio: (snapshot.data ?? 3 / 2).clamp(3 / 4, 2.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                itemCount: count,
                onPageChanged: (page) => setState(() => _currentPage = page),
                itemBuilder: (_, index) =>
                    _attachment(widget.attachments[index]),
              ),
              if (count > 1)
                Positioned(
                  bottom: 8,
                  right: 10,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: const ShapeDecoration(
                        color: Color(0x8C000000),
                        shape: StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          '${currentPage + 1} / $count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
