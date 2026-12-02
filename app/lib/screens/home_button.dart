import 'package:flutter/material.dart';
import '../i18n.dart';
import '../session.dart';

/// Back to Home from anywhere: closes every pushed screen and selects the Home tab.
void goHome(BuildContext context) {
  shellTab.value = 0;
  Navigator.of(context).popUntil((r) => r.isFirst);
}

/// AppBar used by every screen: same as AppBar plus a Home button.
class TAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? leading, title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool showHome;
  const TAppBar({super.key, this.leading, this.title, this.actions, this.bottom, this.showHome = true});

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) => AppBar(
        automaticallyImplyLeading: false,
        leading: leading,
        title: title,
        bottom: bottom,
        actions: [
          if (showHome)
            IconButton(
            key: const ValueKey('homeButton'),
            tooltip: i18n.t('home'),
            icon: const Icon(Icons.home_rounded),
            onPressed: () => goHome(context),
          ),
          ...?actions,
        ],
      );
}
