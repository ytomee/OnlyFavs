import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/post_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import 'accesses_screen.dart';
import 'feed_screen.dart';
import 'profile_qr_scanner_screen.dart';
import 'profile_screen.dart';
import 'publish_screen.dart';
import 'search_screen.dart';
import 'welcome_screen.dart';

enum _ProfileMenuItem {
  accesses('Acessos', FluentIcons.payment_24_regular),
  scan('Ler QR Code', FluentIcons.qr_code_24_regular),
  logout('Sair', FluentIcons.sign_out_24_regular);

  const _ProfileMenuItem(this.label, this.icon);

  final String label;
  final IconData icon;
}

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
  bool _isLoggingOut = false;
  AppTab _selectedTab = AppTab.feed;
  AppTab _tabBeforePublish = AppTab.feed;
  bool _hasOpenedSearch = false;
  int _profileRefreshCount = 0;

  void _selectTab(AppTab tab) {
    if (tab == _selectedTab && tab != AppTab.profile) return;
    if (_selectedTab == AppTab.search || _selectedTab == AppTab.publish) {
      FocusScope.of(context).unfocus();
    }
    setState(() {
      if (tab == AppTab.publish) _tabBeforePublish = _selectedTab;
      _selectedTab = tab;
      if (tab == AppTab.search) _hasOpenedSearch = true;
      if (tab == AppTab.profile) _profileRefreshCount++;
    });
  }

  Future<void> _scanProfile(int sessionUserId) async {
    final userId = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const ProfileQrScannerScreen()),
    );
    if (!mounted ||
        userId == null ||
        widget.authService.sessionUserId != sessionUserId) {
      return;
    }
    await _openProfile(userId, sessionUserId);
  }

  Future<void> _selectProfileMenu(_ProfileMenuItem item, int sessionUserId) {
    return switch (item) {
      _ProfileMenuItem.accesses => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => AccessesScreen(
            sessionUserId: sessionUserId,
            profileService: widget.profileService,
            postService: widget.postService,
            onOpenProfile: (id) => _openProfile(id, sessionUserId),
          ),
        ),
      ),
      _ProfileMenuItem.scan => _scanProfile(sessionUserId),
      _ProfileMenuItem.logout => _logout(),
    };
  }

  Future<void> _openProfile(
    int userId,
    int sessionUserId, {
    AppTab activeTab = AppTab.profile,
  }) async {
    if (userId == sessionUserId) {
      _selectTab(AppTab.profile);
      return;
    }

    final homeRoute = ModalRoute.of(context);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) {
          void selectTab(AppTab tab) {
            Navigator.popUntil(
              routeContext,
              (route) => route == homeRoute || route.isFirst,
            );
            _selectTab(tab);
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
              currentTab: activeTab,
              onTap: selectTab,
            ),
          );
        },
      ),
    );
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);
    final result = await widget.authService.logout();
    if (!mounted) return;
    setState(() => _isLoggingOut = false);
    if (result['success'] == true) {
      Navigator.pushNamedAndRemoveUntil(context, '/welcome', (route) => false);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result['message'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionUserId = widget.authService.sessionUserId;
    if (sessionUserId == null) return const WelcomeScreen();

    final isPublishing = _selectedTab == AppTab.publish;
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(_selectedTab.title),
        centerTitle: _selectedTab == AppTab.feed ? true : null,
        leading: isPublishing
            ? BackButton(onPressed: () => _selectTab(_tabBeforePublish))
            : null,
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.black,
        scrolledUnderElevation: 0,
        actions: [
          if (_selectedTab == AppTab.profile)
            PopupMenuButton<_ProfileMenuItem>(
              tooltip: 'Menu do perfil',
              icon: const Icon(FluentIcons.list_24_regular),
              enabled: !_isLoggingOut,
              onSelected: (item) => _selectProfileMenu(item, sessionUserId),
              itemBuilder: (_) => [
                for (final item in _ProfileMenuItem.values)
                  PopupMenuItem(
                    value: item,
                    child: Row(
                      children: [
                        Icon(item.icon),
                        const SizedBox(width: 12),
                        Text(item.label),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Mantém cada página e a sua posição de scroll ao mudar de separador.
        child: IndexedStack(
          index: _selectedTab.index,
          children: [
            for (final tab in AppTab.values)
              switch (tab) {
                AppTab.feed => FeedScreen(
                  sessionUserId: sessionUserId,
                  postService: widget.postService,
                  onTabSelected: _selectTab,
                  isActive: _selectedTab == AppTab.feed,
                ),
                AppTab.search =>
                  _hasOpenedSearch
                      ? SearchScreen(
                          key: ValueKey(sessionUserId),
                          sessionUserId: sessionUserId,
                          profileService: widget.profileService,
                          onProfileSelected: (userId) => _openProfile(
                            userId,
                            sessionUserId,
                            activeTab: AppTab.search,
                          ),
                        )
                      : const SizedBox.shrink(),
                AppTab.publish => PublishScreen(
                  key: ValueKey(('publish', sessionUserId)),
                  sessionUserId: sessionUserId,
                  postService: widget.postService,
                  onPublished: () => _selectTab(AppTab.profile),
                ),
                AppTab.profile =>
                  _profileRefreshCount > 0
                      ? ProfileScreen(
                          userId: sessionUserId,
                          sessionUserId: sessionUserId,
                          profileService: widget.profileService,
                          postService: widget.postService,
                          onTabSelected: _selectTab,
                          refreshCount: _profileRefreshCount,
                          isActive: _selectedTab == AppTab.profile,
                        )
                      : const SizedBox.shrink(),
              },
          ],
        ),
      ),
      // Fora do scroll: fica sempre visível nas páginas da aplicação.
      bottomNavigationBar: AppNavBar(
        currentTab: _selectedTab,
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
