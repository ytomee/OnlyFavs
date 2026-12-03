import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/profile_post.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';

class PostCommentsScreen extends StatelessWidget {
  const PostCommentsScreen({
    super.key,
    required this.comments,
    required this.onTabSelected,
  });

  final List<PostComment> comments;
  final ValueChanged<int> onTabSelected;

  Widget _commentTile(BuildContext context, PostComment comment) {
    final createdOn = comment.createdOn?.toLocal();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.fieldBackground,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              children: [
                Text(
                  comment.name.isEmpty ? 'Utilizador' : comment.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (createdOn != null)
                  Text(
                    MaterialLocalizations.of(context)
                        .formatCompactDate(createdOn),
                    style: const TextStyle(color: AppTheme.grey, fontSize: 13),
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
    final count = comments.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Comentários')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: count == 0
                    ? const Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Ainda não há comentários, sê o primeiro a comentar.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.grey,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                        itemCount: count + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Text(
                              count == 1
                                  ? '1 comentário'
                                  : '$count comentários',
                              style: const TextStyle(
                                color: AppTheme.grey,
                                fontSize: 16,
                              ),
                            );
                          }
                          return _commentTile(context, comments[index - 1]);
                        },
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: TextField(
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Escreve um comentário…',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () {},
                      tooltip: 'Enviar comentário',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.primaryRed,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(FluentIcons.arrow_up_24_regular),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppNavBar(
        currentIndex: AppNavBar.profileIndex,
        onTap: (index) {
          Navigator.pop(context);
          onTabSelected(index);
        },
      ),
    );
  }
}
