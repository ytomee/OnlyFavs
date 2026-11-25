import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/access_settings_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/profile_avatar.dart';
import 'edit_profile_screen.dart';
import 'share_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final int userId;
  final int sessionUserId;
  final ProfileService profileService;
  final ValueChanged<int> onTabSelected;

  const ProfileScreen({
    super.key,
    required this.userId,
    required this.sessionUserId,
    required this.profileService,
    required this.onTabSelected,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? _profile;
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
    if (oldWidget.userId != widget.userId) {
      _profile = null;
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final request = ++_loadRequest;
    final result = await widget.profileService.getProfile(widget.userId);
    if (!mounted || request != _loadRequest) return;
    setState(() {
      _isLoading = false;
      if (result['success'] == true) {
        _profile = result['profile'] as UserProfile;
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
    final banner = profile.banner;
    final fallbackBanner = Image.asset(
      'assets/images/banner.jpg',
      width: double.infinity,
      fit: BoxFit.cover,
    );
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
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 3,
                  child: banner == null
                      ? fallbackBanner
                      : Image.memory(
                          banner,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallbackBanner,
                        ),
                ),
              ),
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
              if (isReserved) ...[
                const SizedBox(height: 14),
                _SubscriptionOffer(monthlyPrice: profile.monthlyPrice),
              ],
              const SizedBox(height: 20),
              Text(
                isOwner
                    ? 'As minhas publicações'
                    : isReserved
                    ? 'Publicações reservadas'
                    : 'Publicações',
                style: TextStyle(
                  fontSize: isOwner ? 22 : 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              if (isReserved && profile.publicationCount > 0)
                const _ReservedContent()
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
                        Icons.photo_library_outlined,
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
  final num? monthlyPrice;

  const _SubscriptionOffer({required this.monthlyPrice});

  @override
  Widget build(BuildContext context) {
    final price = monthlyPrice;
    final amount = price != null && price.isFinite && price >= 0.01
        ? '${price.toStringAsFixed(2).replaceAll('.', ',')} €'
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.lightRed,
        borderRadius: BorderRadius.circular(18),
      ),
      child: amount == null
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
                  onPressed: () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            'As subscrições ainda não estão disponíveis.',
                          ),
                        ),
                      );
                  },
                ),
              ],
            ),
    );
  }
}

class _ReservedContent extends StatelessWidget {
  const _ReservedContent();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          Positioned.fill(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Image.asset(
                'assets/images/banner.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0xA6111822))),
          const SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 32),
              child: Column(
                children: [
                  Icon(Icons.lock_outline, color: Colors.white, size: 28),
                  SizedBox(height: 8),
                  Text(
                    'Conteúdo reservado',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Acesso exclusivo a subscritores.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
