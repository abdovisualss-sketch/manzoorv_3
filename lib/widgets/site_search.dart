// البحث في الموقع كله: الصفحات، الأعداد، الأنشطة، القاموس، والاستبيانات
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/glossary.dart';
import '../theme.dart';
import 'common.dart';

class _Hit {
  const _Hit(this.title, this.kind, this.icon, this.route, {this.args, this.extra = ''});
  final String title, kind, route, extra;
  final IconData icon;
  final Object? args;
}

const _pages = <_Hit>[
  _Hit('الرئيسية', 'صفحة', Icons.home_outlined, '/'),
  _Hit('ليه منظور؟', 'صفحة', Icons.help_outline, '/why'),
  _Hit('خدعوك فقالوا', 'صفحة', Icons.lightbulb_outline, '/myths'),
  _Hit('فريق العمل', 'صفحة', Icons.groups_outlined, '/team'),
  _Hit('الأعداد', 'صفحة', Icons.menu_book_outlined, '/issues'),
  _Hit('الأنشطة', 'صفحة', Icons.event_outlined, '/activities'),
  _Hit('قاموس منظور', 'صفحة', Icons.translate, '/glossary'),
  _Hit('الاستبيانات', 'صفحة', Icons.poll_outlined, '/surveys', extra: 'استبيان الاستبانات استبانة'),
  _Hit('الإشعارات', 'صفحة', Icons.notifications_none, '/notifications'),
  _Hit('حمّل التطبيق', 'صفحة', Icons.file_download_outlined, '/download', extra: 'تنزيل pdf'),
  _Hit('الإعدادات', 'صفحة', Icons.settings_outlined, '/settings', extra: 'المظهر الوضع الليلي'),
];

Future<void> showSiteSearch(BuildContext context) async {
  final app = context.app;
  final all = <_Hit>[
    ..._pages,
    for (final i in app.issues)
      _Hit(i.title, 'عدد ${arNum(i.n)}', Icons.auto_stories_outlined, i.out ? '/read' : '/issues', args: i.out ? ReaderArgs(issue: i.n) : null),
    for (final a in app.activities) _Hit(a.title, 'نشاط', Icons.extension_outlined, '/activities', extra: a.materials),
    for (final t in app.glossary) _Hit(t.term, 'مصطلح', Icons.abc, '/glossary', args: t.id, extra: '${t.aliases.join(' ')} ${t.english ?? ''} ${t.short}'),
  ];
  final hit = await showDialog<_Hit>(context: context, builder: (_) => _SearchDialog(all));
  if (hit != null && context.mounted) goTo(context, hit.route, args: hit.args);
}

class _SearchDialog extends StatefulWidget {
  const _SearchDialog(this.items);
  final List<_Hit> items;
  @override
  State<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<_SearchDialog> {
  late final List<_Hit> _items = [...widget.items];
  String _q = '';

  @override
  void initState() {
    super.initState();
    if (kBackendOn) _loadSurveys();
  }

  Future<void> _loadSurveys() async {
    try {
      final rows = await Supabase.instance.client.from('surveys').select('title').order('created_at', ascending: false);
      if (!mounted) return;
      setState(() => _items.addAll([for (final r in rows) _Hit('${r['title']}', 'استبيان', Icons.poll_outlined, '/surveys')]));
    } catch (_) {} // البحث يفضل شغال حتى لو الاستبيانات ما اتحملتش
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final q = normalizeArabic(_q.trim());
    final hits = q.isEmpty ? widget.items.where((h) => h.kind == 'صفحة').toList() : _items.where((h) => normalizeArabic('${h.title} ${h.kind} ${h.extra}').contains(q)).take(30).toList();

    return Dialog(
      backgroundColor: pal.card,
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(16, 60, 16, 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: pal.line, width: 3)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _q = v),
              onSubmitted: (_) {
                if (q.isNotEmpty && hits.isNotEmpty) Navigator.pop(context, hits.first);
              },
              style: bodyStyle(pal.fg, 16, height: 1.5),
              decoration: InputDecoration(
                hintText: 'دوّر في منظور…',
                hintStyle: bodyStyle(pal.muted, 16, height: 1.5),
                prefixIcon: Icon(Icons.search, color: pal.fg),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(99)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: pal.line, width: 2)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: pal.accent, width: 3)),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: hits.isEmpty
                  ? Padding(padding: const EdgeInsets.all(24), child: Text('مفيش نتايج. جرّب كلمة تانية.', style: bodyStyle(pal.muted, 16)))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: hits.length,
                      itemBuilder: (c, i) {
                        final h = hits[i];
                        return ListTile(
                          leading: Icon(h.icon, color: pal.fg),
                          title: Text(h.title, style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.5)),
                          subtitle: Text(h.kind, style: bodyStyle(pal.muted, 13, height: 1.4)),
                          onTap: () => Navigator.pop(context, h),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
