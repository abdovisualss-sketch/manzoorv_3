// الغلاف اللي بيلفّ كل الصفحات:
//  • موبايل (٧٦٠ أو أقل): شريط سفلي بخمس أيقونات (الرئيسية / الأعداد / الأنشطة / الإشعارات / حسابي)
//  • الأعرض من كده: مفيش حاجة بتتضاف، الهيدر (SiteHeader) بيعمل شغل الموقع كله
//  • القارئ وتسجيل الدخول: من غير شريط (شاشة كاملة)
import 'package:material_ui/material_ui.dart';

import '../responsive.dart';
import '../theme.dart';
import 'common.dart';
import 'nazzour_chat.dart';

class _Tab {
  const _Tab(this.path, this.label, this.icon, this.activeIcon);
  final String path, label;
  final IconData icon, activeIcon;
}

const _tabs = <_Tab>[
  _Tab('/', 'الرئيسية', Icons.home_outlined, Icons.home_rounded),
  _Tab('/issues', 'الأعداد', Icons.menu_book_outlined, Icons.menu_book_rounded),
  _Tab('/activities', 'الأنشطة', Icons.event_outlined, Icons.event_rounded),
  _Tab('/surveys', 'الاستبيانات', Icons.poll_outlined, Icons.poll_rounded),
  _Tab('/notifications', 'الإشعارات', Icons.notifications_none_rounded, Icons.notifications_rounded),
  _Tab('/profile', 'حسابي', Icons.person_outline_rounded, Icons.person_rounded),
];

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.path, required this.child});

  /// مسار الصفحة الحالية (بيتحدد في main.dart)
  final String path;
  final Widget child;

  /// صفحات من غير شريط سفلي
  static const _bare = {'/read', '/login'};

  /// صفحات من غير نظّور (القارئ شاشة كاملة)
  static const _noNazzour = {'/read'};

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final barMode = context.isMobile && !_bare.contains(path);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showBar = barMode && !keyboard; // الشريط بيختفي لما الكيبورد يفتح

    // الشجرة ثابتة في كل الحالات (الصفحة دايمًا أول عنصر في الـ Column) عشان مكان التمرير ميضيعش لما العرض يتغيّر
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            // الصفحة دايمًا أول عنصر في الـStack، ونظّور فوقها (الشجرة ثابتة برضه)
            child: Stack(
              fit: StackFit.expand,
              children: [
                ShellInfo(
                  bottomBar: barMode,
                  // الشريط فيه SafeArea لوحده، فبنشيل الحشو السفلي من الصفحة عشان ميتحسبش مرتين
                  child: MediaQuery.removePadding(context: context, removeBottom: showBar, child: child),
                ),
                if (!_noNazzour.contains(path)) Positioned.fill(child: NazzourLayer(bottomInset: showBar ? 0 : MediaQuery.paddingOf(context).bottom)),
              ],
            ),
          ),
          if (showBar) _BottomBar(pal: app.pal, path: path, unread: app.unread),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.pal, required this.path, required this.unread});
  final Pal pal;
  final String path;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: pal.glass ? pal.card : pal.g,
        border: Border(top: BorderSide(color: pal.glass ? alpha(pal.line, .16) : pal.y, width: pal.glass ? 1 : 3)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final t in _tabs)
                Expanded(
                  child: _TabItem(
                    pal: pal,
                    tab: t,
                    active: t.path == path,
                    badge: t.path == '/notifications' ? unread : 0,
                    onTap: () {
                      if (t.path != path) goTo(context, t.path);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.pal, required this.tab, required this.active, required this.badge, required this.onTap});
  final Pal pal;
  final _Tab tab;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = pal.glass ? pal.fg : pal.cr; // لون الأيقونات الهادية
    return Tap(
      onTap: onTap,
      label: badge > 0 ? '${tab.label}: ${arNum(badge)} جديد' : tab.label,
      selected: active,
      radius: 18,
      builder: (c, s) {
        return AnimatedScale(
          scale: s.down ? .92 : 1,
          duration: const Duration(milliseconds: 150),
          curve: kEase,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: kEase,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: active ? pal.y : alpha(ink, s.hover ? .14 : 0),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(active ? tab.activeIcon : tab.icon, size: 24, color: active ? pal.g : ink),
                    if (badge > 0) PositionedDirectional(top: -6, end: -9, child: _Badge(count: badge, pal: pal)),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              // ٦ تابات: على الشاشات الضيقة الاسم بيصغر بدل ما يتقص
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tab.label,
                  maxLines: 1,
                  style: bodyStyle(active ? (pal.glass ? pal.accent : pal.y) : ink, 12, w: active ? FontWeight.w700 : FontWeight.w500, height: 1.3),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// نفس شارة الجرس في الهيدر: دايرة كورال بعدّاد
class _Badge extends StatelessWidget {
  const _Badge({required this.count, required this.pal});
  final int count;
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: pal.coral, borderRadius: BorderRadius.circular(99), border: Border.all(color: pal.glass ? pal.card : pal.g, width: 2)),
      child: Text(count > 9 ? '٩+' : arNum(count), style: bodyStyle(pal.g, 11, w: FontWeight.w700, height: 1.2)),
    );
  }
}
