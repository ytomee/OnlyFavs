import 'dart:async';

import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../models/purchase_access.dart';
import '../models/user_profile.dart';
import '../services/post_service.dart';
import '../services/profile_service.dart';
import '../services/purchase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/profile_avatar.dart';
import 'post_comments_screen.dart';
import 'purchase_screen.dart';

class AccessesScreen extends StatefulWidget {
  const AccessesScreen({
    super.key,
    required this.sessionUserId,
    required this.profileService,
    required this.postService,
    required this.onOpenProfile,
    this.purchaseService,
  });

  final int sessionUserId;
  final ProfileService profileService;
  final PostService postService;
  final Future<void> Function(int) onOpenProfile;
  final PurchaseService? purchaseService;

  @override
  State<AccessesScreen> createState() => _AccessesScreenState();
}

class _AccessesScreenState extends State<AccessesScreen> {
  late final PurchaseService _purchases;
  late final Timer _clock;
  late Future<({List<PurchaseAccess> accesses, String? error})> _accesses;
  bool _showHistory = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _purchases = widget.purchaseService ?? PurchaseService();
    _accesses = _purchases.getMine(sessionUserId: widget.sessionUserId);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    if (widget.purchaseService == null) _purchases.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _accesses = _purchases.getMine(sessionUserId: widget.sessionUserId);
    });
    await _accesses;
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _openAccess(PurchaseAccess access, {num? renewalAmount}) async {
    final profileId = access.profileId;
    if (_opening || profileId == null) return;
    if (renewalAmount == null && access.status != PurchaseAccessStatus.active) {
      setState(() {});
      return;
    }
    setState(() => _opening = true);
    try {
      if (access.isSubscription && renewalAmount == null) {
        await widget.onOpenProfile(profileId);
        return;
      }

      final result = await widget.profileService.getProfile(
        userId: profileId,
        sessionUserId: widget.sessionUserId,
      );
      if (!mounted) return;
      if (result['success'] != true) {
        _showMessage(result['message'] as String);
        return;
      }

      final profile = result['profile'] as UserProfile;
      final postId = access.postId;
      final posts = result['posts'] as List<ProfilePost>;
      final post = posts.where((post) => post.id == postId).firstOrNull;
      if (postId != null && post == null) {
        _showMessage('Publicação indisponível.');
        return;
      }
      if (renewalAmount != null) {
        final purchased = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => postId == null
                ? PurchaseScreen.subscription(
                    profile: profile,
                    amount: renewalAmount,
                    sessionUserId: widget.sessionUserId,
                    purchaseService: _purchases,
                  )
                : PurchaseScreen.post(
                    profile: profile,
                    amount: renewalAmount,
                    sessionUserId: widget.sessionUserId,
                    postId: postId,
                    purchaseService: _purchases,
                  ),
          ),
        );
        if (mounted && purchased == true) {
          setState(() => _showHistory = false);
          await _reload();
        }
      } else if (post != null && post.isVisible) {
        final response = await Navigator.push<PostCommentsResult>(
          context,
          MaterialPageRoute(
            builder: (_) => PostCommentsScreen(
              post: post,
              profile: profile,
              sessionUserId: widget.sessionUserId,
              postService: widget.postService,
              title: 'Publicação',
            ),
          ),
        );
        if (mounted && response == PostCommentsResult.commentSent) {
          _showMessage('Comentário publicado.');
        }
      } else {
        _showMessage('O acesso a esta publicação está indisponível.');
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Os meus acessos',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: FutureBuilder(
              future: _accesses,
              builder: (context, snapshot) {
                final result = snapshot.data;
                final waiting =
                    snapshot.connectionState != ConnectionState.done;
                final entries = result?.accesses.where(
                  (access) =>
                      (access.status != PurchaseAccessStatus.active) ==
                      _showHistory,
                );
                return RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Text(
                        'As tuas compras, num só lugar.',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final (label, history) in [
                            ('Ativos', false),
                            ('Histórico', true),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              labelStyle: TextStyle(
                                color: _showHistory == history
                                    ? AppTheme.primaryRed
                                    : AppTheme.grey,
                              ),
                              selected: _showHistory == history,
                              showCheckmark: false,
                              side: BorderSide.none,
                              shape: const StadiumBorder(),
                              backgroundColor: _cardBackground,
                              selectedColor: AppTheme.lightRed,
                              onSelected: (_) =>
                                  setState(() => _showHistory = history),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (waiting || _opening) const LinearProgressIndicator(),
                      if (!waiting &&
                          (result?.error != null || snapshot.hasError))
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Text(
                                result?.error ?? 'Não foi possível carregar os teus acessos.',
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: _reload,
                                child: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        )
                      else if (!waiting && (entries == null || entries.isEmpty))
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _showHistory
                                ? 'O teu histórico está vazio.'
                                : 'Ainda não tens acessos ativos.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      else if (!waiting && entries != null)
                        for (final access in entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _AccessCard(
                              access: access,
                              onOpen: _opening
                                  ? null
                                  : () => _openAccess(access),
                              onRenew: _opening
                                  ? null
                                  : (amount) => _openAccess(
                                      access,
                                      renewalAmount: amount,
                                    ),
                            ),
                          ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

const _cardBackground = Color(0xFFF5F5F7);
const _activeColor = Color(0xFF137753);

class _AccessCard extends StatelessWidget {
  const _AccessCard({
    required this.access,
    required this.onOpen,
    required this.onRenew,
  });

  final PurchaseAccess access;
  final VoidCallback? onOpen;
  final ValueChanged<num>? onRenew;

  @override
  Widget build(BuildContext context) {
    final status = access.status;
    final expired = status == PurchaseAccessStatus.expired;
    final active = status == PurchaseAccessStatus.active;
    final subscription = access.isSubscription;
    final endsAt = access.endsAt;
    final renewalAmount = access.renewalAmount;
    final buttonStyle = FilledButton.styleFrom(
      foregroundColor: AppTheme.primaryRed,
      backgroundColor: AppTheme.lightRed,
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: expired ? AppTheme.lightRed : _cardBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              children: [
                ProfileAvatar(image: access.avatar, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    access.accountName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              subscription ? 'Subscrição' : access.title,
              style: const TextStyle(fontSize: 16),
            ),
            Text(switch (status) {
              PurchaseAccessStatus.active => _remainingTime(endsAt!),
              PurchaseAccessStatus.expired =>
                'Expirado em ${_formatDate(endsAt!)}.',
              PurchaseAccessStatus.declined => 'Pagamento recusado',
              PurchaseAccessStatus.pending => 'Pagamento pendente',
            }, style: TextStyle(color: active ? _activeColor : AppTheme.grey)),
            if (active && !access.canOpen)
              Text(
                access.profileId == null
                    ? 'Perfil do criador indisponível.'
                    : 'Conteúdo indisponível.',
                style: const TextStyle(color: AppTheme.grey),
              ),
            if (active)
              FilledButton(
                style: buttonStyle,
                onPressed: access.canOpen ? onOpen : null,
                child: Text(subscription ? 'Ver perfil' : 'Ver publicação'),
              )
            else if (expired &&
                renewalAmount != null &&
                access.profileId != null)
              TextButton(
                onPressed: onRenew == null
                    ? null
                    : () => onRenew!(renewalAmount),
                child: const Text('Renovar manualmente'),
              ),
          ],
        ),
      ),
    );
  }

  static String _remainingTime(DateTime end) {
    final remaining = end.difference(DateTime.now());
    if (remaining <= Duration.zero) return 'Expirado';
    if (remaining < const Duration(minutes: 1)) {
      return 'Resta menos de 1 minuto';
    }
    final (unit, singular, plural) = remaining.inDays > 0
        ? (const Duration(days: 1), 'dia', 'dias')
        : remaining.inHours > 0
        ? (const Duration(hours: 1), 'hora', 'horas')
        : (const Duration(minutes: 1), 'minuto', 'minutos');
    final count = (remaining.inMilliseconds / unit.inMilliseconds).ceil();
    return count == 1 ? 'Resta 1 $singular' : 'Restam $count $plural';
  }

  static String _formatDate(DateTime date) {
    const months = [
      'jan.',
      'fev.',
      'mar.',
      'abr.',
      'mai.',
      'jun.',
      'jul.',
      'ago.',
      'set.',
      'out.',
      'nov.',
      'dez.',
    ];
    final local = date.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}
