// مخّ نظّور (النسخة الموجّهة): بيجاوب من محتوى التطبيق نفسه (الأعداد والأنشطة والفريق والإشعارات...)
// من غير إنترنت ولا API. الأسئلة بتيجي من أزرار جاهزة أو من كلمات مفتاحية في كلام المستخدم.
//
// عشان تعمل النسخة الذكية بعدين (Supabase Edge Function + نموذج ذكاء اصطناعي):
// اعمل كلاس جديد يـimplements NazzourBrain وبدّل `GuidedBrain()` في NazzourChat تحت. الواجهة مش هتتغيّر.
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../theme.dart';
import '../widgets/nazzour.dart' show NazzourMood;

// ===================== الرسايل =====================

/// زرار جوه الرد: يا يفتح صفحة (route)، يا ينفّذ حاجة ويرجّع جملة تأكيد
class NzAction {
  const NzAction.go(this.label, this.route) : run = null;
  const NzAction.run(this.label, this.run) : route = null;
  final String label;
  final String? route;
  final String Function(AppController app)? run;
}

/// اقتراح سريع تحت الرد (بيتبعت كسؤال)
class NzChip {
  const NzChip(this.topic, this.label);
  final String topic, label;
}

class NzReply {
  const NzReply(this.text, {this.mood = NazzourMood.explaining, this.actions = const <NzAction>[], this.chips = const <NzChip>[]});
  final String text;
  final NazzourMood mood;
  final List<NzAction> actions;
  final List<NzChip> chips;
}

class NzMessage {
  NzMessage.user(this.text)
      : fromBot = false,
        mood = NazzourMood.idle,
        actions = const <NzAction>[],
        chips = const <NzChip>[],
        revealed = true;
  NzMessage.bot(NzReply r)
      : fromBot = true,
        text = r.text,
        mood = r.mood,
        actions = r.actions,
        chips = r.chips,
        revealed = false;

  final bool fromBot;
  final String text;
  final NazzourMood mood;
  final List<NzAction> actions;
  final List<NzChip> chips;

  /// الرد اتكتب كله (الأزرار بتظهر بعدها)
  bool revealed;
}

// ===================== الاقتراحات =====================

const _cAccount = NzChip('account', 'إزاي أعمل حساب؟');
const _cIssues = NzChip('issues', 'فين الأعداد؟');
const _cInside = NzChip('inside', 'إيه جوه العدد الأول؟');
const _cRead = NzChip('read', 'إزاي أقرا العدد؟');
const _cDownload = NzChip('download', 'أنزّل الـPDF إزاي؟');
const _cMyths = NzChip('myths', 'إيه «خدعولك فقالوا»؟');
const _cMythAgain = NzChip('myths', 'معتقد تاني');
const _cActs = NzChip('activities', 'في أنشطة؟');
const _cTeam = NzChip('team', 'مين الفريق؟');
const _cNews = NzChip('news', 'إيه الجديد؟');
const _cSub = NzChip('subscribe', 'إزاي أشترك بالإيميل؟');
const _cSettings = NzChip('settings', 'أظبط المظهر والخط');
const _cWhy = NzChip('why', 'منظور ده إيه؟');
const _cMore = NzChip('menu', 'موضوع تاني');

// ===================== المخّ =====================

abstract class NazzourBrain {
  /// أول رسالة لما حد يدوس على نظّور: شرح بسيط للمنصة
  NzReply intro(AppController app);
  NzReply welcome(AppController app);
  Future<NzReply> reply(String text, AppController app, {String? topic});
}

/// تطبيع عربي بسيط: شيل التشكيل والتطويل ووحّد الألف والياء والتاء المربوطة
String _norm(String s) {
  var t = s.toLowerCase();
  t = t.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  t = t.replaceAll(RegExp(r'[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  t = t.replaceAll(RegExp(r'[^\u0621-\u064Aa-z0-9\s]'), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _plural(int n, String one, String two, String few, String many) {
  if (n == 1) return one;
  if (n == 2) return two;
  return n <= 10 ? '${arNum(n)} $few' : '${arNum(n)} $many';
}

class _Topic {
  _Topic(this.id, List<String> words, this.build) : keys = [for (final w in words) _norm(w)];
  final String id;
  final List<String> keys;
  final NzReply Function(AppController a) build;

  /// الكلمة القصيرة لازم تكون كلمة كاملة، والطويلة تتدوّر عليها جوه الجملة
  int score(String q, Set<String> tokens) {
    var s = 0;
    for (final k in keys) {
      final ascii = k.codeUnits.every((c) => c < 128);
      final short = k.length < (ascii ? 3 : 4);
      if (short ? tokens.contains(k) : q.contains(k)) s += k.length;
    }
    return s;
  }
}

class GuidedBrain implements NazzourBrain {
  GuidedBrain() {
    _topics = [
      _Topic('hello', ['ازيك', 'اهلا', 'مرحبا', 'السلام', 'هاي', 'صباح الخير', 'مساء الخير', 'hello', 'hi', 'هلا'], _hello),
      _Topic('thanks', ['شكرا', 'تسلم', 'مشكور', 'ميرسي', 'thanks', 'thank'], _thanks),
      _Topic('who', ['انت مين', 'مين انت', 'اسمك', 'نظور مين', 'بتعمل ايه', 'بتعمل اي'], _who),
      _Topic('menu', ['قايمه', 'موضوعات', 'مساعده', 'help', 'اساعد'], _menu),
      _Topic('account', ['حساب', 'اسجل', 'سجل', 'تسجيل', 'انشاء', 'دخول', 'ادخل', 'لوجين', 'login', 'password', 'كلمه السر', 'باسورد', 'نسيت', 'خروج'], _account),
      _Topic('issues', ['العدد', 'اعداد', 'الاعداد', 'اصدار', 'عدد'], _issues),
      _Topic('inside', ['جوه العدد', 'محتوي', 'ابواب', 'فهرس', 'فصول', 'فيه ايه', 'في العدد'], _inside),
      _Topic('read', ['اقرا', 'قراءه', 'قارئ', 'القارئ', 'اقلب', 'صفحات', 'اكمل قراءه'], _read),
      _Topic('download', ['pdf', 'تنزيل', 'نزل', 'تحميل', 'حمل', 'download'], _download),
      _Topic('myths', ['خدعولك', 'معتقد', 'معتقدات', 'خرافه', 'خرافات', 'اشاعه', 'فقالوا', 'myth'], _myths),
      _Topic('activities', ['نشاط', 'انشطه', 'activity', 'تمرين', 'تجربه', 'ورقه وقلم'], _activities),
      _Topic('team', ['فريق', 'مين عمل', 'مين صمم', 'مين كتب', 'المصممين', 'الكتاب', 'اعضاء', 'team', 'مين وراكم'], _team),
      _Topic('news', ['جديد', 'اشعار', 'اشعارات', 'تنبيه', 'اخبار', 'حصل ايه'], _news),
      _Topic('subscribe', ['اشترك', 'اشتراك', 'ايميل', 'بريد', 'نشره', 'newsletter', 'subscribe'], _subscribe),
      _Topic('settings', ['مظهر', 'ثيم', 'الثيم', 'داكن', 'دارك', 'ليلي', 'فاتح', 'خط', 'الخط', 'حجم', 'كبر', 'صغر', 'تباين', 'حركه', 'اعدادات', 'اظبط', 'ضبط'], _settings),
      _Topic('why', ['ليه منظور', 'فكره المجله', 'رساله', 'رؤيه', 'عن المجله', 'مجله منظور', 'ايه منظور', 'هدف', 'منظور ده'], _why),
      _Topic('tour', ['المنصه', 'فيها ايه', 'فيه ايه هنا', 'ايه اللي هنا', 'عن الموقع', 'عن التطبيق', 'ايه الموقع ده', 'ايه التطبيق ده'], _intro),
    ];
    _byId = {for (final t in _topics) t.id: t};
  }

  late final List<_Topic> _topics;
  late final Map<String, _Topic> _byId;
  final _rnd = Random();

  @override
  NzReply intro(AppController a) => _intro(a);

  @override
  NzReply welcome(AppController a) {
    final n = a.user?.name.replaceAll('*', '').trim();
    final hi = (n == null || n.isEmpty) ? 'أهلًا بيك!' : 'أهلًا يا $n!';
    return NzReply(
      '$hi أنا نظّور، مرشدك في منظور. اسألني عن أي حاجة في التطبيق، أو اختار من تحت.',
      mood: NazzourMood.greeting,
      chips: [if (a.user == null) _cAccount, _cIssues, _cMyths, _cActs, _cNews, _cTeam, _cSettings],
    );
  }

  @override
  Future<NzReply> reply(String text, AppController a, {String? topic}) async {
    if (topic != null) {
      final t = _byId[topic];
      if (t != null) return t.build(a);
    }
    final q = _norm(text);
    if (q.isEmpty) return _fallback();

    // سؤال عن باب معيّن من العدد
    for (final c in kChapters) {
      if (c.title.contains('خدعولك')) continue; // ده ليه موضوع لوحده (myths)
      if (q.contains(_norm(c.title))) return _chapter(c);
    }

    final tokens = q.split(' ').toSet();
    _Topic? best;
    var bestScore = 0;
    for (final t in _topics) {
      final s = t.score(q, tokens);
      if (s > bestScore) {
        best = t;
        bestScore = s;
      }
    }
    return best?.build(a) ?? _fallback();
  }

  // ---------- الردود ----------

  /// شرح بسيط لإيه اللي في المنصة (بيتعرض لما حد يدوس على نظّور)
  NzReply _intro(AppController a) {
    final last = a.issues.where((i) => i.out).lastOrNull;
    final b = StringBuffer('أهلًا بيك في منظور! دي مجلة بتغيّر نظرتنا للإعاقة. هتلاقي هنا:');
    if (last != null) b.write('\n• العدد ${arNum(last.n)} «${last.title}»: تقراه صفحة صفحة أو تنزّله PDF.');
    b
      ..write('\n• «خدعولك فقالوا»: جمل شائعة بنفكّكها ونوريك حقيقتها.')
      ..write('\n• أنشطة تجرّبها بنفسك.')
      ..write('\n• الفريق اللي عمل المجلة.')
      ..write('\n• حساب وإشعارات واشتراك بالإيميل، عشان كل جديد يوصلك.')
      ..write('\n\nاختار من تحت وأوصّلك على طول.');
    return NzReply(
      b.toString(),
      mood: NazzourMood.explaining,
      actions: [if (last != null) const NzAction.go('ابدأ بقراءة العدد', '/read')],
      chips: [_cMyths, _cActs, _cTeam, if (a.user == null) _cAccount, _cSettings],
    );
  }

  NzReply _fallback() => const NzReply(
        'مفهمتش قصدك بالظبط. جرّب تسألني بكلمات تانية، أو اختار من دول:',
        mood: NazzourMood.confused,
        chips: [_cAccount, _cIssues, _cActs, _cNews, _cSettings],
      );

  NzReply _hello(AppController a) => NzReply('أهلًا بيك! عايز تعرف إيه عن منظور؟', mood: NazzourMood.greeting, chips: [_cIssues, _cMyths, _cActs, _cMore]);

  NzReply _thanks(AppController a) => const NzReply('العفو! لو احتجت أي حاجة تانية أنا هنا.', mood: NazzourMood.happy, chips: [_cMore]);

  NzReply _who(AppController a) => const NzReply(
        'أنا نظّور! اسمي من «منظور»، وشغلتي أوريك التطبيق من كل زاوية. بجاوب عن الأعداد والأنشطة والحساب والإعدادات، وبوصّلك للصفحة اللي عايزها. ولو سؤالك خرج عن كده هقولك بصراحة إني مفهمتش.',
        mood: NazzourMood.happy,
        chips: [_cWhy, _cIssues, _cMore],
      );

  NzReply _menu(AppController a) => NzReply(
        'اتفضل، اختار موضوع:',
        mood: NazzourMood.explaining,
        chips: [if (a.user == null) _cAccount, _cIssues, _cInside, _cRead, _cDownload, _cMyths, _cActs, _cTeam, _cNews, _cSub, _cSettings, _cWhy],
      );

  NzReply _account(AppController a) {
    final u = a.user;
    if (u != null) {
      return NzReply(
        'إنت مسجّل دخول أصلًا باسم ${u.name.replaceAll('*', '')}. من «ملفي الشخصي» تقدر تغيّر اسمك أو صورتك أو كلمة السر، وتسجّل خروج.',
        mood: NazzourMood.happy,
        actions: [NzAction.go('افتح ملفي الشخصي', '/profile')],
        chips: const [_cRead, _cSub, _cMore],
      );
    }
    final b = StringBuffer()
      ..write('عشان تعمل حساب:\n')
      ..write('١. دوس «افتح صفحة الدخول» تحت.\n')
      ..write('٢. اختار تاب «حساب جديد».\n')
      ..write('٣. اكتب اسمك وإيميلك، وكلمة سر ٨ حروف على الأقل (هتشوف قوتها وإنت بتكتب)، وأكّدها في الخانة اللي بعدها.\n')
      ..write('٤. سيب «خليني مسجّل دخول» متعلّم لو عايز التطبيق يفتكرك.\n')
      ..write('٥. دوس «اعمل الحساب».\n\n')
      ..write('ولو عندك حساب خلاص، اختار تاب «تسجيل الدخول».');
    if (a.backend.remote) b.write(' وممكن يوصلك إيميل تأكيد بعد التسجيل: دوس على اللينك اللي فيه وبعدها سجّل دخول.');
    if (a.auth.canReset) b.write(' ولو نسيت كلمة السر، دوس «نسيت كلمة السر؟» تحت خانة الإيميل.');
    if (a.auth.canSocial) b.write(' وأسرع حاجة: دوس «المتابعة بحساب جوجل» أو «المتابعة بحساب فيسبوك» تحت الفورم وهتدخل بضغطة واحدة من غير كلمة سر.');
    if (a.auth.isLocal) b.write('\n\nمعلومة: الحساب هنا بيتحفظ على الجهاز ده بس.');
    return NzReply(
      b.toString(),
      actions: [NzAction.go('افتح صفحة الدخول', '/login')],
      chips: const [_cRead, _cSub, _cMore],
    );
  }

  NzReply _issues(AppController a) {
    final all = a.issues;
    final out = all.where((i) => i.out).toList();
    final soon = all.where((i) => !i.out).toList();
    final b = StringBuffer();
    if (out.isEmpty) {
      b.write('لسه مفيش أعداد نزلت.');
    } else {
      final last = out.last;
      b.write('آخر عدد نزل: العدد ${arNum(last.n)} «${last.title}» (${last.date}).');
    }
    final next = soon.firstOrNull;
    if (next != null && next.title != 'قريبًا') {
      b.write(' والعدد ${arNum(next.n)} عن «${next.title}» جاي قريب.');
    } else if (soon.isNotEmpty) {
      b.write(' والأعداد الجاية قريبًا.');
    }
    return NzReply(
      b.toString(),
      actions: [
        NzAction.go('افتح الأعداد', '/issues'),
        if (out.isNotEmpty) NzAction.go('اقرأ العدد ${arNum(out.last.n)}', '/read'),
      ],
      chips: const [_cInside, _cRead, _cDownload],
    );
  }

  NzReply _inside(AppController a) {
    final b = StringBuffer('جوه العدد الأول ${arNum(kChapters.length)} أبواب:');
    for (final c in kChapters) {
      b.write('\n• ${c.title} (ص ${c.pages})');
    }
    b.write('\n\nاسألني عن أي باب بالاسم وأقولك فيه إيه.');
    return NzReply(
      b.toString(),
      actions: [NzAction.go('افتح القارئ', '/read')],
      chips: const [_cMyths, _cDownload, _cMore],
    );
  }

  NzReply _chapter(Chapter c) => NzReply(
        'باب «${c.title}» (ص ${c.pages}): ${c.desc}',
        actions: [NzAction.go('افتح القارئ', '/read')],
        chips: const [_cInside, _cRead],
      );

  NzReply _read(AppController a) => NzReply(
        'القارئ بيعرضلك العدد صفحة صفحة زي المجلة الورق، وتقلّب الصفحات بإيدك. ${a.user == null ? 'ولو سجّلت دخول بنحفظ آخر صفحة وصلتلها.' : 'وبما إنك مسجّل دخول، بنحفظ آخر صفحة وصلتلها في كل عدد.'}',
        actions: [
          NzAction.go('افتح القارئ', '/read'),
          if (a.user == null) NzAction.go('سجّل دخول', '/login'),
        ],
        chips: const [_cInside, _cDownload, _cMore],
      );

  NzReply _download(AppController a) => const NzReply(
        'تقدر تنزّل العدد PDF من صفحة التحميل. على الموبايل والكمبيوتر الملف بيتفتح بتطبيق الـPDF اللي عندك.',
        actions: [NzAction.go('افتح صفحة التحميل', '/download')],
        chips: [_cRead, _cIssues, _cMore],
      );

  NzReply _myths(AppController a) {
    final issue = a.issues.where((i) => i.out).lastOrNull?.n ?? 1;
    final list = a.mythsFor(issue);
    if (list.isEmpty) {
      return const NzReply(
        'في «خدعولك فقالوا» بنفكّك الجمل الشائعة عن الإعاقة واحدة واحدة. بس مفيش معتقدات معروضة دلوقتي.',
        actions: [NzAction.go('افتح الصفحة', '/myths')],
        chips: [_cInside, _cMore],
      );
    }
    final m = list[_rnd.nextInt(list.length)];
    return NzReply(
      'في «خدعولك فقالوا» بنفكّك الجمل الشائعة عن الإعاقة واحدة واحدة. خد دي مثلًا:\n\nبيقولوا: «${m.claim}»\nوالحقيقة: ${m.truth}',
      actions: [NzAction.go('افتح الصفحة', '/myths')],
      chips: const [_cMythAgain, _cActs, _cMore],
    );
  }

  NzReply _activities(AppController a) {
    final acts = a.activities;
    if (acts.isEmpty) {
      return const NzReply('لسه مفيش أنشطة نزلت. أول ما تنزل هتلاقيها هنا وفي الإشعارات.', chips: [_cNews, _cSub, _cMore]);
    }
    final last = acts.last;
    return NzReply(
      'عندنا ${_plural(acts.length, 'نشاط واحد', 'نشاطين', 'أنشطة', 'نشاط')}. آخرهم «${last.title}» (${last.kind.label}، ${last.time}، ${last.materials}). الأنشطة بتكمّل أبواب العدد، وبعضها ورقة وقلم وبعضها تفاعلي أو جماعي.',
      actions: [NzAction.go('افتح الأنشطة', '/activities')],
      chips: const [_cMyths, _cSub, _cMore],
    );
  }

  NzReply _team(AppController a) {
    final byRole = <String, List<String>>{};
    for (final m in kTeam) {
      (byRole[m.role] ??= []).add(m.name);
    }
    final b = StringBuffer('فريق منظور ${arNum(kTeam.length)} أشخاص:');
    byRole.forEach((role, names) => b.write('\n• $role: ${names.join('، ')}'));
    return NzReply(
      b.toString(),
      actions: [NzAction.go('قابل الفريق', '/team')],
      chips: const [_cWhy, _cIssues, _cMore],
    );
  }

  NzReply _news(AppController a) {
    final list = a.notices.take(3).toList();
    final b = StringBuffer(a.unread > 0 ? 'عندك ${_plural(a.unread, 'إشعار جديد', 'إشعارين جداد', 'إشعارات جديدة', 'إشعار جديد')}.' : 'مفيش إشعارات جديدة.');
    if (list.isNotEmpty) {
      b.write('\n\nآخر حاجة:');
      for (final n in list) {
        b.write('\n• ${n.title} (${agoAr(n.at)})');
      }
    }
    if (!a.notifyOn) b.write('\n\nإشعارات التطبيق مقفولة عندك، وتقدر تفتحها من الإعدادات.');
    return NzReply(
      b.toString(),
      actions: [NzAction.go('افتح الإشعارات', '/notifications'), if (!a.notifyOn) NzAction.go('الإعدادات', '/settings')],
      chips: const [_cSub, _cActs, _cMore],
    );
  }

  NzReply _subscribe(AppController a) {
    final s = a.sub;
    final text = s != null
        ? 'إنت مشترك بإيميل ${s.email}، وكل عدد ونشاط جديد هيوصلك عليه.'
        : 'تقدر تشترك بإيميلك من «الإعدادات»، وكل عدد ونشاط جديد هيوصلك. ممكن يوصلك إيميل تأكيد: دوس على اللينك اللي فيه وخلاص.';
    return NzReply(
      text,
      actions: [NzAction.go('افتح الإعدادات', '/settings')],
      chips: const [_cNews, _cSettings, _cMore],
    );
  }

  NzReply _settings(AppController a) => NzReply(
        'من «الإعدادات» تظبط المظهر (فاتح أو داكن أو زي جهازك)، وحجم الخط، والتباين العالي، وتقليل الحركة، والإشعارات. وتقدر تجرّب من هنا على طول:',
        actions: [
          NzAction.run('بدّل فاتح / داكن', (x) {
            x.setThemeMode(x.dark ? ThemeChoice.light : ThemeChoice.dark);
            return x.dark ? 'اتحوّلنا للوضع الداكن.' : 'رجعنا للوضع الفاتح.';
          }),
          NzAction.run('كبّر الخط', (x) {
            x.bumpFont(10);
            return 'الخط بقى ${arNum(x.fontPct.round())}٪.';
          }),
          NzAction.run('صغّر الخط', (x) {
            x.bumpFont(-10);
            return 'الخط بقى ${arNum(x.fontPct.round())}٪.';
          }),
          NzAction.run('تباين عالٍ', (x) {
            x.toggleHc();
            return x.hc ? 'شغّلت التباين العالي.' : 'قفلت التباين العالي.';
          }),
          NzAction.run('قلّل الحركة', (x) {
            x.setReduceMotion(!x.reduceMotion);
            return x.reduceMotion ? 'قلّلت الحركة، وأنا كمان هثبت مكاني.' : 'رجّعت الحركة.';
          }),
          NzAction.go('كل الإعدادات', '/settings'),
        ],
        chips: const [_cNews, _cSub, _cMore],
      );

  NzReply _why(AppController a) => NzReply(
        'منظور مجلة بتغيّر نظرتنا للإعاقة: بنفكّك الجمل الشائعة، وبنحكي حكايات ناس ملهمة، وبنقترح ${kSolutions.map((s) => s.title).join(' و')}. وعنوان العدد الأول: «${kIssues.first.title}».',
        actions: [NzAction.go('اعرف أكتر', '/why')],
        chips: const [_cInside, _cMyths, _cTeam],
      );
}

// ===================== حالة الشات =====================

/// حالة محادثة نظّور (واحدة للتطبيق كله، عشان المحادثة تفضل لما تتنقّل بين الصفحات)
class NazzourChat extends ChangeNotifier {
  NazzourChat._();
  static final NazzourChat instance = NazzourChat._();

  /// للنسخة الذكية بعدين: بدّل GuidedBrain بكلاس بيكلّم السيرفر
  final NazzourBrain brain = GuidedBrain();

  final List<NzMessage> messages = [];
  bool open = false, thinking = false, talking = false;
  bool tagSeen = false; // فقاعة «محتاج مساعدة؟» بتظهر مرة واحدة بس
  NazzourMood mood = NazzourMood.idle;

  int _gen = 0;
  bool _wantFocus = false;
  Timer? _settleTimer;

  // ---------- إظهار / إخفاء نظّور ومكانه على الشاشة (بيتحفظوا على الجهاز) ----------
  static const _hiddenKey = 'manzour-nz-hidden', _dockKey = 'manzour-nz-dock-right', _liftKey = 'manzour-nz-lift';
  SharedPreferences? _prefs;
  bool _loaded = false, _loading = false;
  bool _hidden = false, _dockRight = false, _undoVisible = false;
  double _lift = 0;
  Timer? _undoTimer;

  /// الحالة اتحمّلت من التخزين؟ (الزرار العايم مبيظهرش قبل كده عشان مايومضش لو كان مخفي)
  bool get loaded => _loaded;

  /// المستخدم شال نظّور من الشاشة (بيرجّعه من الإعدادات أو من «تراجع»)
  bool get hidden => _hidden;

  /// نظّور لازق في الحافة اليمين (false = الشمال، وده الافتراضي)
  bool get dockRight => _dockRight;

  /// ارتفاعه عن الحافة السفلية بالبكسل
  double get lift => _lift;

  /// رسالة «تراجع» ظاهرة بعد الإخفاء
  bool get undoVisible => _undoVisible;

  /// بتتنادى من build في أكتر من مكان: بتحمّل مرة واحدة بس
  void ensureLoaded() {
    if (_loaded || _loading) return;
    _loading = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      _hidden = p.getBool(_hiddenKey) ?? false;
      _dockRight = p.getBool(_dockKey) ?? false;
      final l = p.getDouble(_liftKey) ?? 0;
      _lift = l < 0 ? 0 : l;
    } catch (_) {
      // مفيش تخزين: نكمّل بالإعدادات الافتراضية
    }
    _loaded = true;
    _loading = false;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final p = _prefs ??= await SharedPreferences.getInstance();
      await p.setBool(_hiddenKey, _hidden);
      await p.setBool(_dockKey, _dockRight);
      await p.setDouble(_liftKey, _lift);
    } catch (_) {}
  }

  /// بيشيل نظّور من الشاشة. undo = true بيظهر «تراجع» لـ٦ ثواني (من الإعدادات بيتبعت undo: false)
  void hide({bool undo = true}) {
    if (_hidden) return;
    _hidden = true;
    if (open) close();
    _undoTimer?.cancel();
    _undoVisible = undo;
    if (undo) {
      _undoTimer = Timer(const Duration(seconds: 6), () {
        _undoVisible = false;
        notifyListeners();
      });
    }
    unawaited(_save());
    notifyListeners();
  }

  /// بيرجّع نظّور للشاشة
  void restore() {
    _undoTimer?.cancel();
    if (!_hidden && !_undoVisible) return;
    _hidden = false;
    _undoVisible = false;
    unawaited(_save());
    notifyListeners();
  }

  /// بيفتكر مكان نظّور بعد ما المستخدم يسحبه: أنهي حافة، وارتفاعه عن تحت
  void setDock(bool right, double lift) {
    _dockRight = right;
    _lift = lift < 0 ? 0 : lift;
    unawaited(_save());
    notifyListeners();
  }

  bool takeFocusRequest() {
    final v = _wantFocus;
    _wantFocus = false;
    return v;
  }

  void openPanel(AppController a) {
    if (open) return;
    open = true;
    tagSeen = true;
    _wantFocus = true;
    if (messages.isEmpty) {
      _push(brain.intro(a), a);
    } else {
      mood = NazzourMood.greeting;
      notifyListeners();
      _settle();
    }
  }

  void close() {
    if (!open) return;
    open = false;
    talking = false;
    final last = messages.lastOrNull;
    if (last != null) last.revealed = true; // لو قفل وهو بيكتب
    mood = NazzourMood.idle;
    notifyListeners();
  }

  void reset(AppController a) {
    _gen++;
    _settleTimer?.cancel();
    messages.clear();
    thinking = false;
    talking = false;
    mood = NazzourMood.idle;
    if (open) {
      _push(brain.welcome(a), a);
    } else {
      notifyListeners();
    }
  }

  Future<void> ask(AppController a, String text, {String? topic}) async {
    final t = text.trim();
    if (t.isEmpty || thinking) return;
    _settleTimer?.cancel();
    messages.add(NzMessage.user(t));
    thinking = true;
    talking = false;
    mood = NazzourMood.thinking;
    final gen = ++_gen;
    notifyListeners();

    final started = DateTime.now();
    NzReply r;
    try {
      r = await brain.reply(t, a, topic: topic);
    } catch (_) {
      r = const NzReply('حصلت مشكلة عندي. جرّب تاني بعد شوية.', mood: NazzourMood.confused, chips: [_cMore]);
    }
    // أقل مدة «تفكير» عشان الحركة تبان (ومن غير انتظار لو الحركة مقلّلة)
    if (!a.reduceMotion) {
      final left = 700 - DateTime.now().difference(started).inMilliseconds;
      if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
    }
    if (gen != _gen) return; // اتعمل reset في النص
    thinking = false;
    _push(r, a);
  }

  /// زرار بينفّذ حاجة (زي تكبير الخط) وبيرد بجملة تأكيد
  void runAction(NzAction act, AppController a) {
    final fn = act.run;
    if (fn == null) return;
    final done = fn(a);
    _push(NzReply(done, mood: NazzourMood.happy, chips: const [NzChip('settings', 'أظبط حاجة تانية'), _cMore]), a);
  }

  /// الواجهة بتنادي عليها لما الرد يخلّص كتابة
  void revealed(NzMessage m) {
    if (m.revealed && !talking) return;
    m.revealed = true;
    if (identical(messages.lastOrNull, m)) {
      talking = false;
      notifyListeners();
      _settle();
    }
  }

  void _push(NzReply r, AppController a) {
    final m = NzMessage.bot(r);
    if (a.reduceMotion) m.revealed = true;
    messages.add(m);
    mood = r.mood;
    talking = !m.revealed;
    notifyListeners();
    if (m.revealed) _settle();
  }

  /// بعد ما يخلّص كلام بثانيتين تقريبًا بيرجع هادي
  void _settle() {
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 1800), () {
      if (!thinking && !talking && mood != NazzourMood.idle) {
        mood = NazzourMood.idle;
        notifyListeners();
      }
    });
  }
}
