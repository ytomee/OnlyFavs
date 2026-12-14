import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../models/user_profile.dart';
import '../services/post_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/access_settings_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/profile_banner.dart';
import '../widgets/profile_post_card.dart';
import '../widgets/reserved_post_content.dart';
import 'edit_profile_screen.dart';
import 'post_comments_screen.dart';
import 'purchase_screen.dart';
import 'share_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final int userId;
  final int sessionUserId;
  final ProfileService profileService;
  final PostService postService;
  final ValueChanged<int> onTabSelected;
  final int refreshCount;
  final bool isActive;

  const ProfileScreen({
    super.key,
    required this.userId,
    required this.sessionUserId,
    required this.profileService,
    required this.postService,
    required this.onTabSelected,
    this.refreshCount = 0,
    this.isActive = true,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? _profile;
  List<ProfilePost> _posts = const [];
  Map<int, Future<void>> _pendingLikes = {};
  bool _isLoading = true;
  String? _error;
  int _loadRequest = 0;

  bool get _isOwnProfile => widget.userId == widget.sessionUserId;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final identityChanged =
        oldWidget.userId != widget.userId ||
        oldWidget.sessionUserId != widget.sessionUserId;
    if (identityChanged) {
      _profile = null;
      _posts = const [];
      _pendingLikes = {};
    }
    if (identityChanged || oldWidget.refreshCount != widget.refreshCount) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final request = ++_loadRequest;
    if (_pendingLikes.isNotEmpty) {
      await Future.wait(_pendingLikes.values);
      if (!mounted || request != _loadRequest) return;
    }
    final result = await widget.profileService.getProfile(
      userId: widget.userId,
      sessionUserId: widget.sessionUserId,
    );
    if (!mounted || request != _loadRequest) return;
    setState(() {
      _isLoading = false;
      if (result['success'] == true) {
        _profile = result['profile'] as UserProfile;
        _posts = result['posts'] as List<ProfilePost>;
      } else {
        _error = result['message'] as String;
      }
    });
  }

  Future<void> _editProfile() async {
    if (!_isOwnProfile) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          userId: widget.userId,
          sessionUserId: widget.sessionUserId,
          profileService: widget.profileService,
          onTabSelected: widget.onTabSelected,
        ),
      ),
    );
    if (!mounted || saved != true) return;
    await _refreshAfterSave('Perfil atualizado com sucesso.');
  }

  Future<void> _configureAccess(UserProfile profile) async {
    if (!_isOwnProfile) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccessSettingsDialog(
        profile: profile,
        profileService: widget.profileService,
      ),
    );
    if (!mounted || saved != true) return;
    await _refreshAfterSave('Configuração guardada.');
  }

  Future<void> _refreshAfterSave(String message) async {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    // Guardar e voltar a carregar são operações separadas.
    await _loadProfile();
    if (!mounted || _error == null) return;
    setState(() {
      _error =
          'As alterações foram guardadas, mas não foi possível carregar '
          'o perfil atualizado. $_error';
    });
  }

  Future<void> _openComments(ProfilePost post, UserProfile profile) async {
    final userId = widget.userId;
    final sessionUserId = widget.sessionUserId;
    final result = await Navigator.push<PostCommentsResult>(
      context,
      MaterialPageRoute(
        builder: (_) => PostCommentsScreen(
          post: post,
          profile: profile,
          sessionUserId: sessionUserId,
          postService: widget.postService,
          onTabSelected: widget.onTabSelected,
        ),
      ),
    );
    if (!mounted ||
        result == null ||
        widget.userId != userId ||
        widget.sessionUserId != sessionUserId) {
      return;
    }
    if (result == PostCommentsResult.commentSent) {
      await _refreshAfterSave('Comentário publicado.');
    } else {
      await _loadProfile();
    }
  }

  Future<void> _subscribe(UserProfile profile, num amount) async {
    final sessionUserId = widget.sessionUserId;
    final purchased = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PurchaseScreen.subscription(
          profile: profile,
          amount: amount,
          sessionUserId: sessionUserId,
        ),
      ),
    );
    if (mounted &&
        purchased == true &&
        widget.userId == profile.id &&
        widget.sessionUserId == sessionUserId) {
      await _loadProfile();
    }
  }

  void _togglePostLike(ProfilePost post) {
    final postId = post.id;
    if (_isLoading || postId == null || _pendingLikes.containsKey(postId)) {
      return;
    }
    setState(() {
      _pendingLikes[postId] = _savePostLike(post, postId);
    });
  }

  Future<void> _savePostLike(ProfilePost post, int postId) async {
    final pendingLikes = _pendingLikes;
    final result = await widget.postService.setLike(
      sessionUserId: widget.sessionUserId,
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
        _posts = [
          for (final item in _posts)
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _loadProfile,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }
    final profile = _profile!;
    final isOwner = _isOwnProfile;
    final isReserved = !isOwner && !profile.isPublic;
    final countStyle = TextStyle(fontSize: isOwner ? null : 12);
    final secondaryCountStyle = countStyle.copyWith(color: AppTheme.grey);
    final buttonStyle = FilledButton.styleFrom(
      backgroundColor: AppTheme.lightRed,
      foregroundColor: AppTheme.primaryRed,
      disabledBackgroundColor: AppTheme.lightRed,
      disabledForegroundColor: AppTheme.primaryRed,
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

    return SingleChildScrollView(
      key: const PageStorageKey('profile-scroll'),
      padding: isOwner
          ? const EdgeInsets.all(24)
          : const EdgeInsets.fromLTRB(18, 4, 18, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileBanner(image: profile.banner),
              SizedBox(height: isOwner ? 24 : 16),
              Row(
                children: [
                  ProfileAvatar(image: profile.avatar, size: isOwner ? 64 : 56),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          style: TextStyle(
                            fontSize: isOwner ? 26 : 24,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.handle,
                          style: TextStyle(
                            fontSize: isOwner ? 16 : 14,
                            color: AppTheme.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: isOwner ? 20 : 12),
              Chip(
                label: Text(
                  profile.isPublic ? 'Perfil público' : 'Perfil protegido',
                ),
                labelStyle: TextStyle(
                  color: profile.isPublic
                      ? const Color(0xFF147D59)
                      : AppTheme.primaryRed,
                  fontSize: isOwner ? null : 12,
                ),
                backgroundColor: profile.isPublic
                    ? AppTheme.fieldBackground
                    : AppTheme.lightRed,
                visualDensity: isOwner ? null : VisualDensity.compact,
                padding: isOwner
                    ? null
                    : const EdgeInsets.symmetric(horizontal: 8),
                labelPadding: isOwner ? null : EdgeInsets.zero,
                materialTapTargetSize: isOwner
                    ? null
                    : MaterialTapTargetSize.shrinkWrap,
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
              SizedBox(height: isOwner ? 16 : 12),
              Text(
                profile.biography.isEmpty
                    ? 'Ainda não há biografia.'
                    : profile.biography,
                style: TextStyle(
                  fontSize: isOwner ? 16 : 13,
                  height: isOwner ? 1.5 : 1.4,
                  color: AppTheme.grey,
                ),
              ),
              SizedBox(height: isOwner ? 20 : 14),
              Wrap(
                spacing: isOwner ? 20 : 16,
                runSpacing: 8,
                children: [
                  Text(
                    '${profile.publicationCount} publicações',
                    style: countStyle,
                  ),
                  Text(
                    '${profile.photoCount} fotografias',
                    style: secondaryCountStyle,
                  ),
                  Text(
                    '${profile.videoCount} vídeos',
                    style: secondaryCountStyle,
                  ),
                ],
              ),
              if (isOwner) ...[
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton(
                      onPressed: _editProfile,
                      style: buttonStyle,
                      child: const Text('Editar perfil'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ShareProfileScreen(
                            profile: profile,
                            onTabSelected: widget.onTabSelected,
                          ),
                        ),
                      ),
                      style: buttonStyle,
                      child: const Text('Partilhar'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => _configureAccess(profile),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  child: const Text('Configurar acesso e preços'),
                ),
              ],
              if (isReserved && !profile.isSubscribed) ...[
                const SizedBox(height: 14),
                _SubscriptionOffer(
                  profile: profile,
                  onSubscribe: (amount) => _subscribe(profile, amount),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                isOwner
                    ? 'As minhas publicações'
                    : isReserved && _posts.isEmpty
                    ? 'Publicações reservadas'
                    : 'Publicações',
                style: TextStyle(
                  fontSize: isOwner ? 22 : 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              if (_posts.isNotEmpty)
                for (final (index, post) in _posts.indexed) ...[
                  if (index > 0) const SizedBox(height: 24),
                  ProfilePostCard(
                    post: post,
                    profile: profile,
                    sessionUserId: widget.sessionUserId,
                    postService: widget.postService,
                    isActive: widget.isActive,
                    onLikePressed:
                        post.id == null || _pendingLikes.containsKey(post.id)
                        ? null
                        : () => _togglePostLike(post),
                    onCommentsPressed: () => _openComments(post, profile),
                    onPurchased: _loadProfile,
                  ),
                ]
              else if (isReserved && profile.publicationCount > 0)
                ReservedPostContent(profile: profile)
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: AppTheme.fieldBackground,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.lightGrey),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        FluentIcons.image_multiple_24_regular,
                        size: 36,
                        color: AppTheme.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        profile.publicationCount == 0
                            ? 'Ainda não há publicações.'
                            : 'As publicações vão aparecer aqui.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.grey),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionOffer extends StatelessWidget {
  final UserProfile profile;
  final ValueChanged<num> onSubscribe;

  const _SubscriptionOffer({
    required this.profile,
    required this.onSubscribe,
  });

  @override
  Widget build(BuildContext context) {
    final price = profile.monthlyPrice;
    final hasOffer = price != null && price.isFinite && price >= 0.01;
    final amount = hasOffer ? formatPurchaseAmount(price) : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.lightRed,
        borderRadius: BorderRadius.circular(18),
      ),
      child: !hasOffer
          ? const Text(
              'A subscrição ainda não está disponível para este perfil.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      amount,
                      style: const TextStyle(
                        color: AppTheme.primaryRed,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('/ mês', style: TextStyle(color: AppTheme.grey)),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Acesso às publicações exclusivas do perfil.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  text: 'Subscrever por $amount',
                  onPressed: () => onSubscribe(price),
                ),
              ],
            ),
    );
  }
}
