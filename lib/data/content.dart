// محتوى العدد الأول: عدّل النصوص والصور هنا بدل ما تدوّر جوه الواجهات.
// (نفس ملفات data/issue1.js و issues.js و pages.js و activities.js في الموقع)
import 'package:material_ui/material_ui.dart';

const kDeepGreen = Color(0xFF0E3B2C);
const kLogo = 'assets/images/logo.png';
const kIssue1Pdf = 'assets/downloads/manzour-issue-1.pdf';

class Chapter {
  const Chapter(this.title, this.pages, this.desc, this.image, this.readerPage);
  final String title, pages, desc, image;
  final int readerPage; // رقم الصفحة في القارئ (بيبدأ من ١)
}

class Myth {
  const Myth(this.claim, this.truth, {this.id, this.issue = 1, this.image, this.slot, this.hidden = false});
  final String claim, truth;
  final String? id; // null = معتقد جوه الكود (kMyths) ولسه ما اتعدّلش
  final int issue;
  final String? image; // مسار asset جوه التطبيق، أو رابط https لو الصورة اترفعت من الأدمن
  /// مفتاح المعتقد اللي جوه الكود لما يتعدّل أو يتخبّى من الأدمن: «رقم العدد:ترتيبه» زي 1:0
  /// (المعتقد اللي اتضاف من الأدمن من أول مرة مالوش slot)
  final String? slot;
  final bool hidden; // معتقد جوه الكود الأدمن حذفه: بيتخبّى من غير ما الكود يتغيّر

  /// معتقد جوه الكود (kMythsByIssue) بعد ما بنديله مكانه (العدد وترتيبه) عشان يتعدّل أو يتحذف
  Myth inSlot(int issue, String slot) => Myth(claim, truth, issue: issue, image: image, slot: slot);

  /// صف من جدول myths في Supabase
  factory Myth.fromRow(Map<String, dynamic> r) => Myth(
        (r['claim'] ?? '').toString(),
        (r['truth'] ?? '').toString(),
        id: r['id']?.toString(),
        issue: (r['issue'] as num).toInt(),
        image: _cleanUrl(r['image_url']),
        slot: _cleanUrl(r['slot']),
        hidden: r['hidden'] == true,
      );
}

class Solution {
  const Solution(this.title, this.text);
  final String title, text;
}

class Member {
  const Member(this.name, this.role, this.photo, this.color);
  final String name, role, photo;
  final Color color;
}

class Issue {
  const Issue({required this.n, required this.title, required this.date, this.cover, this.pdf, this.out = false});
  final int n;
  final String title, date;
  final String? cover, pdf; // مسار asset جوه التطبيق، أو رابط https لو العدد اتنشر من الأدمن
  final bool out;

  /// العدد اتنشر من السيرفر (الغلاف والـPDF روابط مش ملفات جوه التطبيق)
  bool get remote => pdf != null && pdf!.startsWith('http');

  /// صف من جدول issues في Supabase
  factory Issue.fromRow(Map<String, dynamic> r) => Issue(
        n: (r['n'] as num).toInt(),
        title: (r['title'] ?? '').toString(),
        date: (r['date_text'] ?? '').toString(),
        cover: _cleanUrl(r['cover_url']),
        pdf: _cleanUrl(r['pdf_url']),
        out: true,
      );
}

String? _cleanUrl(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

/// صورة غلاف: ملف جوه التطبيق (asset) أو رابط (للأعداد اللي اتنشرت من الأدمن)
Widget coverImage(String src, {double? width, BoxFit? fit, Alignment alignment = Alignment.center, String? semanticLabel, bool excludeFromSemantics = false}) {
  if (src.startsWith('http')) {
    return Image.network(
      src,
      width: width,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      excludeFromSemantics: excludeFromSemantics,
      errorBuilder: (c, e, s) => const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }
  return Image.asset(src, width: width, fit: fit, alignment: alignment, semanticLabel: semanticLabel, excludeFromSemantics: excludeFromSemantics);
}

class PageImg {
  const PageImg(this.src, this.title);
  final String src, title;
}

/// نوع النشاط: ورقة وقلم / تفاعلي (بيفتح رابط أداة زي Articulate أو Genially) / جماعي أو تجربة عملية
enum ActivityKind { paper, interactive, group }

ActivityKind activityKindFrom(String? s) => switch (s) {
      'interactive' => ActivityKind.interactive,
      'group' => ActivityKind.group,
      _ => ActivityKind.paper,
    };

extension ActivityKindX on ActivityKind {
  String get label => switch (this) { ActivityKind.paper => 'ورقة وقلم', ActivityKind.interactive => 'نشاط تفاعلي', ActivityKind.group => 'جماعي / تجربة عملية' };
  IconData get icon => switch (this) { ActivityKind.paper => Icons.edit_outlined, ActivityKind.interactive => Icons.touch_app_outlined, ActivityKind.group => Icons.groups_outlined };
}

class Activity {
  const Activity({required this.issue, required this.title, required this.time, required this.materials, required this.steps, this.kind = ActivityKind.paper, this.url, this.id});
  final String? id; // null = نشاط جوه الكود (kActivities): بيتمسح من الملف نفسه مش من التطبيق
  final int issue;
  final String title, time, materials;
  final List<String> steps;
  final ActivityKind kind;
  final String? url; // رابط النشاط التفاعلي (https://...)

  Map<String, dynamic> toJson() => {'id': id, 'issue': issue, 'title': title, 'time': time, 'materials': materials, 'steps': steps, 'kind': kind.name, 'url': url};

  /// صف من جدول activities في Supabase
  factory Activity.fromRow(Map<String, dynamic> r) => Activity(
        id: r['id']?.toString(),
        issue: (r['issue'] as num).toInt(),
        title: r['title'] as String,
        time: r['time_text'] as String,
        materials: r['materials'] as String,
        steps: ((r['steps'] as List?) ?? const []).map((e) => e.toString()).toList(),
        kind: activityKindFrom(r['kind']?.toString()),
        url: _cleanUrl(r['url']),
      );

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: _cleanUrl(j['id']),
        issue: (j['issue'] as num).toInt(),
        title: j['title'] as String,
        time: j['time'] as String,
        materials: j['materials'] as String,
        steps: (j['steps'] as List).map((e) => e.toString()).toList(),
        kind: activityKindFrom(j['kind']?.toString()),
        url: _cleanUrl(j['url']),
      );

  /// كود جاهز تلصقه جوه kActivities تحت (بديل «انسخ الكود» في الموقع)
  String toDartCode() {
    String q(String s) => '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll(r'$', r'\$')}"';
    final st = steps.map((s) => '    ${q(s)},').join('\n');
    var extra = '';
    if (kind != ActivityKind.paper) extra += '  kind: ActivityKind.${kind.name},\n';
    if (url != null) extra += '  url: ${q(url!)},\n';
    return 'Activity(\n  issue: $issue,\n$extra  title: ${q(title)},\n  time: ${q(time)},\n  materials: ${q(materials)},\n  steps: [\n$st\n  ],\n),';
  }
}

const kChapters = <Chapter>[
  Chapter('افتتاحية العدد', '٣–٤', 'ليه نقرأ منظور؟ رؤيتنا ورسالتنا في كام سطر.', 'assets/images/c1.jpg', 2),
  Chapter('اللقطة الأولى', '٥–٧', 'المقدمة، وفريق العمل: هي الفكرة صح ولا لأ؟', 'assets/images/c2.jpg', 3),
  Chapter('خدعولك فقالوا', '٨–١٤', 'خمس جمل شائعة بنفكّكها واحدة واحدة.', 'assets/images/c3.jpg', 4),
  Chapter('شخصية العدد', '١٥–١٧', 'طه حسين وأبو العلاء المعري: حكايات بتعلمنا.', 'assets/images/c4.jpg', 5),
  Chapter('مفيش حدود', '١٨–١٩', 'التكنولوجيا المساعدة وحلول السند الثلاثة.', 'assets/images/c5.jpg', 6),
  Chapter('منظور أوسع', '٢٠–٢٢', 'الإعاقة والبيئة، وإمكانية الوصول والتسهيلات.', 'assets/images/c6.jpg', 7),
  Chapter('في العدد القادم', '٢٣–٢٦', 'الإعاقة البصرية والحركية وأبطال العدد.', 'assets/images/c7.jpg', 8),
];

const kMyths = <Myth>[
  Myth('حرام ربنا يعوضه!', 'التعاطف لوحده بيظلم، لأنه بيخلينا نشوف الشخص محتاج شفقة مش فرصة. بدّل الشفقة بالسؤال: كيف نجهّز له فرصة حقيقية؟'),
  Myth('مش هيعرفوا يستخدموا التكنولوجيا خالص', 'همّا مش بس بيعرفوا يستخدموها، دول بيبدعوا بيها لما التصميم يبقى صح. ستيفن هوكينج كان بيتواصل بنظام تكنولوجي متكامل.'),
  Myth('الإتاحة الرقمية بتبوظ شكل التصميم', 'التصميم الجيد لما بيراعي الإتاحة بيخلي الرسالة أوضح، والقراءة أسهل، والواجهة مريحة للعين.'),
  Myth('الأفضل يتعلموا بعيد عن باقي الطلاب', 'بالعكس تمامًا! لما بيتعلموا مع بعض، احنا اللي بنكسب قبلهم: بنتعلم نتعامل ونقبل الاختلاف ونبطّل نبص بنظرة شفقة.'),
  Myth('مناهج الفئات الخاصة لازم تكون أقل مستوى', 'التكييف مش معناه إضعاف المحتوى. الفكرة إننا نقدّم المعلومة وطرق المشاركة بأشكال مرنة ومتنوعة.'),
];

// مفاهيم «خدعولك فقالوا» لكل عدد (٥ في كل عدد).
// العدد اللي مالوش مفتاح هنا (ومفيش له معتقدات اتضافت من الأدمن) بيظهر له «انتظرونا».
// الأدمن يقدر يضيف ويعدّل ويحذف المعتقدات ويحط لها صور من صفحة «خدعولك فقالوا» نفسها (محتاج Supabase).
// ولو عايز تحطها في الكود بدل الأدمن: 2: [Myth(...), ...]
const kMythsByIssue = <int, List<Myth>>{
  1: kMyths,
};

const kSolutions = <Solution>[
  Solution('حلول مادية', 'الأدوات والأجهزة والوسائل.'),
  Solution('حلول فكرية', 'تغيير الفكرة والاستراتيجية نفسها.'),
  Solution('حلول تصميمية', 'تصميم الموقف التعليمي.'),
];

// فريق العمل: ضع صورة كل عضو في assets/images/team/ بنفس الاسم المكتوب هنا (مربعة، ٦٠٠×٦٠٠ تكفي).
// لو الصورة مش موجودة، بيظهر حرف أول الاسم بدالها.
const _roleD = 'الهوية البصرية وتصميم العدد';
const _roleC = 'البحث والإعداد: كتابة المحتوى';
const kTeam = <Member>[
  Member('ياسمين نادر', _roleC, 'assets/images/team/yasmin.jpg', Color(0xFFFF8A6B)),
  Member('العنود علي', _roleC, 'assets/images/team/alanoud.jpg', Color(0xFFFFC93C)),
  Member('عبدالله محمد', _roleD, 'assets/images/team/abdallah.jpg', Color(0xFF9BE0B8)),
  Member('أمير هشام', _roleD, 'assets/images/team/amir.jpg', Color(0xFFFFB199)),
  Member('يوسف ياسر', _roleD, 'assets/images/team/youssef.jpg', Color(0xFFFF8A6B)),
  Member('نورا محمود', _roleC, 'assets/images/team/noura.jpg', Color(0xFFFFC93C)),
];

// الأعداد. لما عدد يطلع: غيّر out لـ true وحط cover و pdf، وضيف صفحاته في kPages.
const kIssues = <Issue>[
  Issue(n: 1, title: 'الاختلاف لا يعني العجز', date: 'نوفمبر ٢٠٢٦', cover: 'assets/images/cover.jpg', pdf: kIssue1Pdf, out: true),
  Issue(n: 2, title: 'الإعاقة البصرية والحركية', date: 'قريبًا'),
  Issue(n: 3, title: 'قريبًا', date: 'قريبًا'),
  Issue(n: 4, title: 'قريبًا', date: 'قريبًا'),
  Issue(n: 5, title: 'قريبًا', date: 'قريبًا'),
];

// صفحات كل عدد في القارئ.
const kPages = <int, List<PageImg>>{
  1: [
    PageImg('assets/images/cover.jpg', 'الغلاف'),
    PageImg('assets/images/c1.jpg', 'الباب الأول: افتتاحية العدد'),
    PageImg('assets/images/c2.jpg', 'الباب الثاني: اللقطة الأولى'),
    PageImg('assets/images/c3.jpg', 'الباب الثالث: خدعولك فقالوا'),
    PageImg('assets/images/c4.jpg', 'الباب الرابع: شخصية العدد'),
    PageImg('assets/images/c5.jpg', 'الباب الخامس: مفيش حدود'),
    PageImg('assets/images/c6.jpg', 'الباب السادس: منظور أوسع'),
    PageImg('assets/images/c7.jpg', 'الباب السابع: في العدد القادم'),
    PageImg('assets/images/next.jpg', 'الغلاف الخلفي: يُتبع'),
  ],
};

// كل نشاط = كائن واحد. الأول ده نشاط تجريبي: عدّله أو امسحه.
const kActivities = <Activity>[
  Activity(
    issue: 1,
    title: 'بدّل الشفقة بسؤال',
    time: '١٠ دقايق',
    materials: 'ورقة وقلم',
    steps: [
      'اكتب ٣ جمل سمعتها عن الإعاقة، زي «حرام ربنا يعوضه».',
      'قدّام كل جملة اكتب السؤال: كيف نجهّز له فرصة حقيقية؟',
      'قارن إجاباتك بحقيقة الجملة في باب «خدعولك فقالوا».',
    ],
  ),
];

// ===================== الإشعارات =====================
// كل إشعار = عدد جديد (issue) أو نشاط جديد (activity) أو تحديث في الموقع (update).
// بدون سيرفر: ضيف إشعار جديد في kNotices (بـ id مختلف) وانشر نسخة جديدة، وهيظهر «جديد» لكل الزوار.
// مع قاعدة بيانات (Supabase): الإشعارات بتيجي من جدول notices وبتوصل لحظيًا، ومعاها إيميل للمشتركين.
enum NoticeKind { issue, activity, update }

NoticeKind noticeKindFrom(String? s) => switch (s) {
      'issue' => NoticeKind.issue,
      'activity' => NoticeKind.activity,
      _ => NoticeKind.update,
    };

extension NoticeKindX on NoticeKind {
  String get label => switch (this) { NoticeKind.issue => 'عدد جديد', NoticeKind.activity => 'نشاط جديد', NoticeKind.update => 'تحديث' };
  String get plural => switch (this) { NoticeKind.issue => 'الأعداد الجديدة', NoticeKind.activity => 'الأنشطة الجديدة', NoticeKind.update => 'تحديثات الموقع' };
  IconData get icon => switch (this) { NoticeKind.issue => Icons.menu_book_outlined, NoticeKind.activity => Icons.extension_outlined, NoticeKind.update => Icons.campaign_outlined };
}

class Notice {
  Notice({required this.id, required this.kind, required this.title, required this.body, required this.at, this.route, this.issue});
  final String id, title, body;
  final NoticeKind kind;
  final DateTime at;
  final String? route; // الصفحة اللي الإشعار بيفتحها: /read أو /activities أو /issues ...
  final int? issue;

  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: j['id'].toString(),
        kind: noticeKindFrom(j['kind']?.toString()),
        title: (j['title'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        at: DateTime.tryParse((j['created_at'] ?? j['at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
        route: j['route']?.toString(),
        issue: (j['issue'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'kind': kind.name, 'title': title, 'body': body, 'at': at.toUtc().toIso8601String(), 'route': route, 'issue': issue};
}

// إشعارات النسخة الحالية (عدّل التواريخ على مزاجك)
final List<Notice> kNotices = [
  Notice(id: 'issue-1', kind: NoticeKind.issue, title: 'العدد الأول نزل: الاختلاف لا يعني العجز', body: 'اقرأه جوه الموقع صفحة صفحة، أو نزّله PDF.', at: DateTime(2026, 11, 1), route: '/read', issue: 1),
  Notice(id: 'update-accounts-2026-12', kind: NoticeKind.update, title: 'صفحات جديدة: ملفي الشخصي والإعدادات والإشعارات', body: 'دلوقتي تقدر تظبط مظهر الموقع والإشعارات، وتشترك عشان كل عدد ونشاط جديد يوصلك على الإيميل.', at: DateTime(2026, 12, 3), route: '/settings'),
];
