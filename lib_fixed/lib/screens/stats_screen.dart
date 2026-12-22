import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets/common.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Future<Map>? _data;
  Future<Map> _load() async => (await Supabase.instance.client.rpc('owner_stats') as Map?) ?? {};

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final owner = context.app.isOwner;
    if (owner) _data ??= _load();
    return SiteScaffold(page: 'stats', children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
        child: W(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: !owner
                  ? Text('الصفحة دي للرئيس بس', style: headStyle(pal.fg, 24))
                  : FutureBuilder<Map>(future: _data, builder: (context, s) => _body(context, s)),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _body(BuildContext context, AsyncSnapshot<Map> s) {
    final pal = context.pal;
    final d = s.data ?? {};
    int v(String k, [String f = 'all']) => ((d[k] as Map?)?[f] as num?)?.toInt() ?? 0;
    final opened = v('open:web') + v('open:android') + v('open:windows');
    Widget tile(String label, String k, IconData icon) => SizedBox(
          width: 200,
          child: NBox(
            radius: 20,
            shadowColor: pal.y,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: pal.accent),
              Text(arNum(v(k)), style: headStyle(pal.fg, 34)),
              Text(label, style: bodyStyle(pal.fg, 15, height: 1.5)),
              if (k != 'subscribers') Text('+${arNum(v(k, 'week'))} آخر ٧ أيام', style: bodyStyle(pal.muted, 13)),
            ]),
          ),
        );
    Widget step(String label, int n) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('$label: ${arNum(n)}', style: bodyStyle(pal.fg, 16, w: FontWeight.w700)),
            LinearProgressIndicator(value: opened == 0 ? 0 : (n / opened).clamp(0.0, 1.0), minHeight: 14, color: pal.coral, backgroundColor: pal.bgAlt, borderRadius: BorderRadius.circular(8)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('مؤشرات منظور', style: headStyle(pal.fg, 28))),
        NBtn(label: 'تحديث', icon: Icons.refresh, kind: BtnKind.outline, small: true, onTap: () => setState(() => _data = _load())),
      ]),
      const SizedBox(height: 18),
      if (s.connectionState != ConnectionState.done)
        const Center(child: CircularProgressIndicator())
      else if (s.hasError)
        Text('مقدرناش نجيب الأرقام. اتأكد إن backend/analytics.sql اتشغّل وإنك داخل بحساب الرئيس.', style: bodyStyle(pal.fg, 16))
      else ...[
        Wrap(spacing: 16, runSpacing: 16, children: [
          tile('حساب مسجّل', 'signups', Icons.person_add_alt),
          tile('اشتراك بالإيميل', 'subscribers', Icons.mail_outline),
          tile('زوار الموقع', 'open:web', Icons.public),
          tile('فتحوا تطبيق الموبايل', 'open:android', Icons.phone_android_outlined),
          tile('فتحوا تطبيق الكمبيوتر', 'open:windows', Icons.desktop_windows_outlined),
          tile('ضغطوا تنزيل الموبايل', 'download:android', Icons.file_download_outlined),
          tile('ضغطوا تنزيل الكمبيوتر', 'download:windows', Icons.file_download_outlined),
          tile('نزّلوا العدد PDF', 'pdf', Icons.picture_as_pdf_outlined),
        ]),
        const SizedBox(height: 32),
        Text('رحلة القارئ', style: headStyle(pal.fg, 24)),
        const SizedBox(height: 12),
        step('فتحوا منظور', opened),
        step('بدأوا يقروا', v('read_start')),
        step('وصلوا لآخر العدد', v('read_end')),
        step('عجبهم', v('like')),
        step('دخلوا الأنشطة', v('activities')),
        step('بدأوا نشاط', v('activity_start')),
      ],
    ]);
  }
}
