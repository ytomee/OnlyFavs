import 'dart:async';

import 'package:flutter/material.dart';

import '../models/search_user.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';

class SearchScreen extends StatefulWidget {
  final int sessionUserId;
  final ProfileService profileService;
  final ValueChanged<int> onProfileSelected;

  const SearchScreen({
    super.key,
    required this.sessionUserId,
    required this.profileService,
    required this.onProfileSelected,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
  int _request = 0;
  String _query = '';
  List<SearchUser>? _users;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final query = value.trim();
    if (query == _query) {
      setState(() {}); // Atualiza a ação de limpar se o texto mudou.
      return;
    }
    _query = query;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _loadProfiles(debounce: query.isNotEmpty);
  }

  void _loadProfiles({bool debounce = false}) {
    _debounce?.cancel();
    final query = _query;
    final request = ++_request;
    setState(() {
      _error = null;
      _users = null;
    });
    if (debounce) {
      _debounce = Timer(
        const Duration(milliseconds: 300),
        () => _fetchProfiles(query, request),
      );
    } else {
      _fetchProfiles(query, request);
    }
  }

  Future<void> _fetchProfiles(String query, int request) async {
    final result = await widget.profileService.searchProfiles(
      sessionUserId: widget.sessionUserId,
      query: query,
    );
    if (!mounted || request != _request) return;
    setState(() {
      if (result['success'] == true) {
        _users = result['users'] as List<SearchUser>;
      } else {
        _error = result['message'] as String?;
        if (_error?.trim().isNotEmpty != true) {
          _error = 'Não foi possível carregar os utilizadores.';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: CustomScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 12),
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onChanged: _onQueryChanged,
                      onSubmitted: (_) {
                        if (_debounce?.isActive == true) _loadProfiles();
                      },
                      decoration: InputDecoration(
                        hintText: 'Nome ou nome de utilizador',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpar pesquisa',
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  _controller.clear();
                                  _onQueryChanged('');
                                },
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              _buildResults(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults() {
    final error = _error;
    if (error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _loadProfiles,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }
    final users = _users;
    if (users == null) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (users.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text(
            'Não foram encontrados utilizadores.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.grey),
          ),
        ),
      );
    }
    return SliverList.separated(
      itemCount: users.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AppTheme.lightGrey),
      itemBuilder: (context, index) {
        final user = users[index];
        final avatar = user.avatar;
        final id = user.id;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.white,
            backgroundImage: const AssetImage('assets/images/user.png'),
            foregroundImage: avatar == null
                ? null
                : ResizeImage(
                    MemoryImage(avatar),
                    width: 144,
                    height: 144,
                    policy: ResizeImagePolicy.fit,
                  ),
            onForegroundImageError: avatar == null ? null : (_, _) {},
          ),
          title: Text(
            user.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            user.username,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.grey),
          ),
          trailing: id == null
              ? null
              : const Icon(Icons.chevron_right, color: AppTheme.grey),
          onTap: id == null
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  widget.onProfileSelected(id);
                },
        );
      },
    );
  }
}
