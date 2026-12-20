// الإشعارات: أي عدد أو نشاط أو تحديث جديد بيظهر هنا
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/page_hero.dart';
import '../widgets/subscribe.dart';

// الصفحات اللي الإشعار يقدر يفتحها (الباقي بيتتجاهل)
const _openRoutes = {'/', '/read', '/issues', '/activities', '/why', '/myths', '/team', '/settings'};

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NoticeKind? _filter;

  void _open(Notice n) {
    context.app.markRead(n.id);
    final r = n.route;
    if (r == null || !_openRoutes.contains(r)) return;
    goTo(context, r, args: r == '/read' ? ReaderArgs(issue: n.issue ?? 1) : null);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final list = app.notices.where((n) => _filter == null || n.kind == _filter).toList();
    final unread = app.unread;

    return SiteScaffold(
      page: 'notifications',
      children: [
        const PageHero(
          kicker: 'جديد منظور',
          title: '*إشعارات* منظور',
          body: 'أي عدد أو نشاط أو تحديث جديد بينزل في الموقع هتلاقيه هنا أول بأول.',
          fan: ['assets/images/cover.jpg', 'assets/images/c3.jpg', 'assets/images/c6.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
          child: W(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 12, children: [
                    Text(unread > 0 ? '${arNum(unread)} إشعار جديد' : 'مفيش إشعارات جديدة', style: headStyle(pal.fg, 28, height: 1.5)),
                    if (unread > 0) NBtn(label: 'علّم الكل مقروء', icon: Icons.done_all, kind: BtnKind.outline, small: true, onTap: app.markAllRead),
                  ]),
                  const SizedBox(height: 14),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    NChip(label: 'الكل', selected: _filter == null, onTap: () => setState(() => _filter = null)),
                    for (final k in NoticeKind.values) NChip(label: k.plural, icon: k.icon, selected: _filter == k, onTap: () => setState(() => _filter = k)),
                  ]),
                  const SizedBox(height: 22),
                  if (list.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('مفيش إشعارات هنا لسه. أول ما ينزل حاجة جديدة هتظهر.', style: bodyStyle(pal.muted, 17.6)))
                  else
                    for (final n in list) ...[
                      _NoticeTile(n: n, read: app.isRead(n.id), onTap: () => _open(n)),
                      const SizedBox(height: 18),
                    ],
                  const SizedBox(height: 26),
                  NBox(radius: 24, shadowColor: pal.y, child: const SubscribeCard()),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.n, required this.read, required this.onTap});
  final Notice n;
  final bool read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Tap(
      onTap: onTap,
      label: '${n.kind.label}: ${n.title}',
      radius: 22,
      builder: (c, s) => NBox(
        lift: 3,
        radius: 22,
        shadowColor: read ? pal.bgAlt : pal.y,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: read ? pal.bgAlt : pal.accent, shape: BoxShape.circle, border: read ? Border.all(color: pal.line, width: 2) : null),
            child: Icon(n.kind.icon, size: 24, color: read ? pal.fg : pal.onAccent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(n.kind.label, style: bodyStyle(pal.link, 14.5, w: FontWeight.w700, height: 1.6)),
                Text(agoAr(n.at), style: bodyStyle(pal.muted, 14.5, height: 1.6)),
                if (!read)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: pal.coral, borderRadius: BorderRadius.circular(99)),
                    child: Text('جديد', style: bodyStyle(kDeepGreen, 13.5, w: FontWeight.w700, height: 1.7)),
                  ),
              ]),
              Text(n.title, style: headStyle(pal.fg, 22, height: 1.55)),
              if (n.body.isNotEmpty) Text(n.body, style: bodyStyle(pal.fg, 16.3, height: 1.8)),
            ]),
          ),
        ]),
      ),
    );
  }
}
