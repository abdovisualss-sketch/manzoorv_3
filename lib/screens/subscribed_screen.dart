// بيظهر بعد ما المشترك يدوس على لينك التأكيد أو إلغاء الاشتراك في الإيميل
import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../widgets/page_hero.dart';

class SubscribedScreen extends StatelessWidget {
  const SubscribedScreen({super.key, this.status = 'confirmed'});
  final String status; // confirmed | unsubscribed | invalid

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final (title, body) = switch (status) {
      'confirmed' => ('اشتراكك اتأكّد', 'تمام! من دلوقتي أي عدد أو نشاط جديد هيوصلك على إيميلك أول ما ينزل.'),
      'unsubscribed' => ('اتلغى اشتراكك', 'مش هنبعتلك إيميلات تانية. تقدر تشترك من جديد في أي وقت من الإعدادات.'),
      _ => ('اللينك مش شغّال', 'اللينك ده منتهي أو اتستخدم قبل كده. جرّب تشترك من جديد من الإعدادات.'),
    };
    return SiteScaffold(
      page: 'settings',
      children: [
        PageHero(kicker: 'الاشتراك بالإيميل', title: '*$title*', body: body, fan: const ['assets/images/cover.jpg', 'assets/images/c3.jpg', 'assets/images/c6.jpg']),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
          child: W(
            child: Wrap(spacing: 14, runSpacing: 14, children: [
              NBtn(label: 'الرئيسية', kind: BtnKind.yellow, onTap: () => goTo(context, '/')),
              NBtn(label: 'الإعدادات', kind: BtnKind.outline, outlineColor: pal.fg, onTap: () => goTo(context, '/settings')),
            ]),
          ),
        ),
      ],
    );
  }
}
