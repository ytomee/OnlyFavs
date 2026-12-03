import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../screens/post_video_screen.dart';
import '../theme/app_theme.dart';
import 'profile_avatar.dart';

class ProfilePostCard extends StatelessWidget {
  const ProfilePostCard({
    super.key,
    required this.post,
    required this.onLikePressed,
    required this.onCommentsPressed,
  });

  final ProfilePost post;
  final VoidCallback? onLikePressed;
  final VoidCallback onCommentsPressed;

  @override
  Widget build(BuildContext context) {
    final createdOn = post.createdOn?.toLocal();
    final profilePicture = post.profilePicture;
    final likesCount = post.likesCount;
    final commentCount = post.comments.length;
    final hasMedia = !post.isVisible || post.attachments.isNotEmpty;
    final actionStyle = TextButton.styleFrom(
      foregroundColor: AppTheme.black,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    return Column(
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
              if (createdOn != null)
                Text(
                  MaterialLocalizations.of(context)
                      .formatCompactDate(createdOn),
                  style: const TextStyle(color: AppTheme.grey, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (hasMedia) ...[
          if (post.isVisible)
            _PostGallery(attachments: post.attachments)
          else
            const ReservedPostContent(),
          if (post.description.isNotEmpty) const SizedBox(height: 12),
        ],
        if (post.description.isNotEmpty)
          Text(
            post.description,
            style: const TextStyle(fontSize: 16, height: 1.45),
          ),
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
  }
}

class ReservedPostContent extends StatelessWidget {
  const ReservedPostContent({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: const AspectRatio(
        aspectRatio: 3 / 2,
        child: ColoredBox(
          color: Colors.black,
          child: Center(
            child: Text(
              'Conteúdo reservado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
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
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => unavailable,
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 3 / 2,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: count,
              onPageChanged: (page) => setState(() => _currentPage = page),
              itemBuilder: (_, index) => _attachment(widget.attachments[index]),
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
                        '${_currentPage + 1} / $count',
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
    );
  }
}
