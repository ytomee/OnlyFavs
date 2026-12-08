import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/post_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';
import 'publish_screen.dart';
import 'search_screen.dart';
import 'welcome_screen.dart';

class HomeScreen extends StatefulWidget {
  final AuthService authService;
  final ProfileService profileService;
  final PostService postService;

  const HomeScreen({
    super.key,
    required this.authService,
    required this.profileService,
    required this.postService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = false;
  int _selectedIndex = 0;
  int _tabBeforePublish = 0;
  bool _hasOpenedSearch = false;
  int _profileRefreshCount = 0;

  static const _titles = [
    'OnlyFavs',
    'Procurar',
    'Nova publicação',
    'O meu perfil',
  ];

  void _selectTab(int index) {
    if (index == _selectedIndex && index != AppNavBar.profileIndex) return;
    if (_selectedIndex == AppNavBar.searchIndex ||
        _selectedIndex == AppNavBar.publishIndex) {
      FocusScope.of(context).unfocus();
    }
    setState(() {
      if (index == AppNavBar.publishIndex) _tabBeforePublish = _selectedIndex;
      _selectedIndex = index;
      if (index == AppNavBar.searchIndex) _hasOpenedSearch = true;
      if (index == AppNavBar.profileIndex) _profileRefreshCount++;
    });
  }

  Future<void> _openSharedProfile(int sessionUserId) async {
    final formKey = GlobalKey<FormState>();
    int? profileId;
    final userId = await showDialog<int>(
      context: context,
      builder: (context) {
        void openProfile() {
          if (formKey.currentState!.validate()) {
            Navigator.pop(context, profileId);
          }
        }

        return AlertDialog(
          title: const Text('Abrir perfil partilhado'),
          scrollable: true,
          content: Form(
            key: formKey,
            child: TextFormField(
              autofocus: true,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              decoration: const InputDecoration(labelText: 'Ligação do perfil'),
              onChanged: (link) =>
                  profileId = ProfileService.sharedProfileId(link),
              onFieldSubmitted: (_) => openProfile(),
              validator: (_) => profileId == null
                  ? 'Introduz uma ligação de perfil do OnlyFavs.'
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: openProfile, child: const Text('Abrir')),
          ],
        );
      },
    );
    if (!mounted || userId == null) return;
    await _openProfile(userId, sessionUserId);
  }

  Future<void> _openProfile(
    int userId,
    int sessionUserId, {
    int activeTab = AppNavBar.profileIndex,
  }) async {
    if (userId == sessionUserId) {
      _selectTab(AppNavBar.profileIndex);
      return;
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) {
          void selectTab(int index) {
            Navigator.pop(routeContext);
            _selectTab(index);
          }

          return Scaffold(
            appBar: AppBar(
              title: const Text(
                'Perfil do criador',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              leadingWidth: 48,
              titleSpacing: 0,
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.black,
              scrolledUnderElevation: 0,
            ),
            body: SafeArea(
              top: false,
              bottom: false,
              child: ProfileScreen(
                userId: userId,
                sessionUserId: sessionUserId,
                profileService: widget.profileService,
                postService: widget.postService,
                onTabSelected: selectTab,
              ),
            ),
            bottomNavigationBar: AppNavBar(
              currentIndex: activeTab,
              onTap: selectTab,
            ),
          );
        },
      ),
    );
  }

  Future<void> _logout() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    final result = await widget.authService.logout();
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result['success'] == true) {
      Navigator.pushNamedAndRemoveUntil(context, '/welcome', (route) => false);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result['message'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.user;
    final sessionUserId = widget.authService.sessionUserId;
    if (user == null || sessionUserId == null) return const WelcomeScreen();

    final isPublishing = _selectedIndex == AppNavBar.publishIndex;
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        leading: isPublishing
            ? BackButton(onPressed: () => _selectTab(_tabBeforePublish))
            : null,
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.black,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Mantém cada página e a sua posição de scroll ao mudar de separador.
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            FeedScreen(
              name: user['Name'] as String,
              email: user['Email'] as String,
              isLoading: _isLoading,
              onLogout: _logout,
              onOpenSharedProfile: _isLoading
                  ? null
                  : () => _openSharedProfile(sessionUserId),
            ),
            if (_hasOpenedSearch)
              SearchScreen(
                key: ValueKey(sessionUserId),
                sessionUserId: sessionUserId,
                profileService: widget.profileService,
                onProfileSelected: (userId) => _openProfile(
                  userId,
                  sessionUserId,
                  activeTab: AppNavBar.searchIndex,
                ),
              )
            else
              const SizedBox.shrink(),
            PublishScreen(
              key: ValueKey(('publish', sessionUserId)),
              sessionUserId: sessionUserId,
              postService: widget.postService,
              onPublished: () => _selectTab(AppNavBar.profileIndex),
            ),
            if (_profileRefreshCount > 0)
              ProfileScreen(
                userId: sessionUserId,
                sessionUserId: sessionUserId,
                profileService: widget.profileService,
                postService: widget.postService,
                onTabSelected: _selectTab,
                refreshCount: _profileRefreshCount,
                isActive: _selectedIndex == AppNavBar.profileIndex,
              )
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
      // Fora do scroll: fica sempre visível nas páginas da aplicação.
      bottomNavigationBar: AppNavBar(
        currentIndex: _selectedIndex,
        onTap: _selectTab,
      ),
    );
    return PopScope<Object?>(
      canPop: !isPublishing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isPublishing) _selectTab(_tabBeforePublish);
      },
      child: scaffold,
    );
  }
}
