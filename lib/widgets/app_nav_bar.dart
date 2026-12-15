import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AppTab {
  feed('Feed', 'Para ti', Icons.home_outlined),
  search('Procurar', 'Procurar', Icons.search),
  publish('Publicar', 'Nova publicação', Icons.add),
  profile('Perfil', 'O meu perfil', Icons.person_outline);

  const AppTab(this.label, this.title, this.icon);

  final String label;
  final String title;
  final IconData icon;
}

class AppNavBar extends StatelessWidget {
  static final _items = List<BottomNavigationBarItem>.unmodifiable([
    for (final tab in AppTab.values)
      BottomNavigationBarItem(icon: Icon(tab.icon), label: tab.label),
  ]);

  final AppTab currentTab;
  final ValueChanged<AppTab>? onTap;

  const AppNavBar({super.key, required this.currentTab, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.lightGrey)),
      ),
      child: BottomNavigationBar(
        currentIndex: currentTab.index,
        onTap: onTap == null ? null : (index) => onTap(AppTab.values[index]),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedItemColor: AppTheme.primaryRed,
        unselectedItemColor: AppTheme.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        iconSize: 28,
        items: _items,
      ),
    );
  }
}
