// قاموس منظور: المصطلحات الصعبة وشرحها بكلام بسيط.
// الملف ده Dart صرف (من غير Flutter): فيه المصطلحات + محرّك بيلاقي المصطلح جوه أي نص عربي (حتى لو
// قبله «ب» أو «ل» أو «و» أو التشكيل مختلف) عشان الموقع يخلّيه قابل للضغط ويفتح شرحه.
// عايز تضيف مصطلح؟ زوّد GlossaryTerm جديد في kGlossary وخلاص: هيظهر في الصفحة وفي النصوص لوحده.
// وكمان المشرف والرئيس بيضيفوا مصطلحات (بصورة) من صفحة القاموس نفسها من غير ما يلمسوا الكود:
// دي بتتخزّن في Supabase (backend/admin_glossary.sql) وبتدخل هنا بـ setCustomGlossary.

enum GlossaryGroup {
  access('الإتاحة'),
  education('التعليم'),
  tech('التكنولوجيا المساعدة'),
  conditions('صعوبات واضطرابات');

  const GlossaryGroup(this.label);
  final String label;
}

class GlossaryTerm {
  const GlossaryTerm({
    required this.id,
    required this.term,
    required this.group,
    required this.short,
    required this.body,
    this.example,
    this.aliases = const [],
    this.english,
    this.imageUrl,
    this.imageAlt,
    this.custom = false,
  });

  final String id;
  final String term; // الاسم اللي بيظهر كعنوان
  final GlossaryGroup group;
  final String short; // سطر واحد
  final String body; // الشرح
  final String? example; // مثال (اختياري)
  final String? english; // المقابل الإنجليزي (اختياري)

  /// صيغ تانية للمصطلح بتتلقط في النص (من غير «ال» التعريف لو عايز، المحرّك بيفهم «ب» و«ل» و«و» قبلها).
  /// الاسم الأساسي [term] بيتلقط تلقائيًا.
  final List<String> aliases;

  /// صورة المصطلح (رابط https من Supabase Storage). اختيارية، وبتتضاف من المشرف والرئيس بس.
  final String? imageUrl;

  /// وصف الصورة لقارئ الشاشة (النص البديل). لو فاضي بنستخدم اسم المصطلح.
  final String? imageAlt;

  /// true = اتضاف من المشرف أو الرئيس (محفوظ في قاعدة البيانات)، وينفع يتعدّل ويتحذف.
  /// false = جوه الكود (kGlossary).
  final bool custom;

  /// صف من جدول glossary_terms في Supabase
  factory GlossaryTerm.fromRow(Map<String, dynamic> r) {
    String? opt(Object? v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    final al = r['aliases'];
    return GlossaryTerm(
      id: r['id'].toString(),
      term: (r['term'] ?? '').toString().trim(),
      group: GlossaryGroup.values.where((g) => g.name == r['group_key']).firstOrNull ?? GlossaryGroup.access,
      short: (r['short'] ?? '').toString().trim(),
      body: (r['body'] ?? '').toString().trim(),
      example: opt(r['example']),
      english: opt(r['english']),
      aliases: al is List ? [for (final a in al) if (a.toString().trim().isNotEmpty) a.toString().trim()] : const [],
      imageUrl: opt(r['image_url']),
      imageAlt: opt(r['image_alt']),
      custom: true,
    );
  }
}

const kGlossary = <GlossaryTerm>[
  // ---------- الإتاحة ----------
  GlossaryTerm(
    id: 'digital-accessibility',
    term: 'الإتاحة الرقمية',
    english: 'Digital Accessibility',
    group: GlossaryGroup.access,
    aliases: ['إتاحة رقمية', 'إتاحة المحتوى الرقمي'],
    short: 'إن المواقع والتطبيقات والملفات يقدر أي حد يستخدمها، حتى لو عنده إعاقة.',
    body: 'تصميم المواقع والتطبيقات والمستندات والفيديوهات بحيث يقدر أي شخص يوصل لها ويفهمها ويستخدمها، سواء كان عنده إعاقة بصرية أو سمعية أو حركية أو صعوبة في التركيز والفهم. مش ميزة إضافية، دي اللي بتخلّي المحتوى مفتوح للكل.',
    example: 'نص بديل بيوصف الصورة لقارئ الشاشة، وتباين ألوان واضح بين الكتابة والخلفية، وترجمة مكتوبة للفيديو، وموقع يتشغّل بلوحة المفاتيح من غير ماوس.',
  ),
  GlossaryTerm(
    id: 'accessibility',
    term: 'إمكانية الوصول',
    english: 'Accessibility',
    group: GlossaryGroup.access,
    aliases: ['امكانية الوصول', 'إمكانية الوصول للمعلومات'],
    short: 'إن الأماكن والمعلومات والخدمات تكون مناسبة للجميع.',
    body: 'إن الأماكن ووسائل المواصلات والمعلومات والخدمات تكون مناسبة ويقدر أي شخص يستخدمها بنفس السهولة بغض النظر عن إعاقته. الإتاحة الرقمية هي نفس الفكرة لكن على المواقع والتطبيقات.',
    example: 'منحدر جنب السلم، ومصعد، ولافتات بخط كبير وواضح، ومستند مكتوب بلغة مبسّطة.',
  ),
  GlossaryTerm(
    id: 'social-model',
    term: 'النموذج الاجتماعي للإعاقة',
    english: 'Social Model of Disability',
    group: GlossaryGroup.access,
    aliases: ['النموذج الاجتماعي'],
    short: 'فكرة بتقول إن الإعاقة بتظهر من التقاء الشخص مع بيئة مش مناسبة.',
    body: 'بدل ما نشوف الإعاقة «عيب في الشخص»، النموذج ده بيقول إنها بتحصل لما حالة الشخص الصحية تقابل بيئة أو تصميم أو نظرة مش مناسبة: سلالم من غير منحدر، أو موقع مش متاح، أو أحكام مسبقة من الناس. ولما البيئة تتعدّل، العائق بيقل.',
  ),
  GlossaryTerm(
    id: 'reasonable-accommodations',
    term: 'التسهيلات المناسبة',
    english: 'Reasonable Accommodations',
    group: GlossaryGroup.access,
    aliases: ['التسهيلات التيسيرية', 'ترتيبات تيسيرية'],
    short: 'تعديلات بتتعمل حسب احتياج شخص معين في موقف معين.',
    body: 'تعديلات بتتوفّر حسب احتياج شخص معين في موقف معين، من غير ما تغيّر الهدف نفسه. المهم إنها تتعمل لحد محتاجها فعلًا، مش للكل بنفس الشكل.',
    example: 'وقت إضافي لطالب في الامتحان، أو توفير المادة الدراسية بخط كبير، أو الاستعانة بمترجم لغة إشارة وقت الحاجة.',
  ),
  GlossaryTerm(
    id: 'wcag',
    term: 'WCAG',
    english: 'Web Content Accessibility Guidelines',
    group: GlossaryGroup.access,
    aliases: ['إرشادات إتاحة محتوى الويب'],
    short: 'الإرشادات الدولية اللي بتقول إزاي نعمل موقع متاح للجميع.',
    body: 'مجموعة إرشادات دولية من منظمة W3C بتحدد إزاي نخلّي محتوى الويب متاح للأشخاص ذوي الإعاقة: من التباين اللوني والنص البديل لحد التنقل بلوحة المفاتيح. أغلب القوانين والمعايير المحلية بتعتمد عليها.',
  ),
  GlossaryTerm(
    id: 'color-contrast',
    term: 'التباين اللوني',
    english: 'Color Contrast',
    group: GlossaryGroup.access,
    aliases: ['تباين الألوان', 'التباين العالي'],
    short: 'الفرق بين لون الكتابة ولون الخلفية.',
    body: 'كل ما الفرق بين لون الكتابة ولون الخلفية يكبر، الكتابة بتبقى أوضح، وده بيفيد ضعاف البصر ومن عندهم عمى ألوان وأي حد بيقرأ في ضوء قوي. المعيار الدولي (WCAG) بيطلب نسبة ٤٫٥ إلى ١ على الأقل للنص العادي.',
    example: 'كتابة رمادي فاتح على خلفية بيضا صعبة القراءة، لكن أسود أو أخضر غامق على كريمي واضحة.',
  ),
  GlossaryTerm(
    id: 'alt-text',
    term: 'النص البديل',
    english: 'Alt Text',
    group: GlossaryGroup.access,
    aliases: ['نص بديل'],
    short: 'وصف مكتوب قصير للصورة.',
    body: 'وصف مكتوب قصير للصورة، بيقراه قارئ الشاشة لمن مش شايف الصورة، وبيظهر كمان لو الصورة ما اتحمّلتش. الوصف الكويس بيقول المهم في الصورة، مش كل تفصيلة فيها.',
    example: '«شباب في مساحة مفتوحة منهم من يستخدم كرسيًا متحركًا» بدل «صورة 1».',
  ),

  // ---------- التعليم ----------
  GlossaryTerm(
    id: 'blended-learning',
    term: 'التعليم المدمج',
    english: 'Blended Learning',
    group: GlossaryGroup.education,
    aliases: ['تعليم مدمج', 'التعلم المدمج', 'التعلّم المدمج', 'تعلم مدمج'],
    short: 'تعليم بيجمع بين الفصل الحقيقي والتعلم على الإنترنت.',
    body: 'أسلوب تعليم بيجمع بين التعلم وجهًا لوجه في الفصل والتعلم الإلكتروني عبر الإنترنت. الطالب بيحضر شرح المعلم في الفصل، وبيكمّل جزء من الدراسة بنفسه على منصة تعليمية أو من خلال فيديوهات وتمارين أونلاين. ما تتلخبطش بينه وبين «الدمج التربوي»، ده معناه تاني.',
  ),
  GlossaryTerm(
    id: 'inclusive-education',
    term: 'الدمج التربوي',
    english: 'Inclusive Education',
    group: GlossaryGroup.education,
    aliases: ['التعليم الدامج', 'الدمج التعليمي', 'التعليم الشامل'],
    short: 'تعليم الطلاب ذوي الإعاقة مع زمايلهم في نفس الفصل.',
    body: 'إن الطلاب ذوي الإعاقة أو صعوبات التعلم يتعلموا مع زمايلهم في نفس المدرسة والفصل العادي، مع توفير الدعم والتسهيلات اللي بتخلّيهم يشاركوا فعلًا مش يكونوا مجرد موجودين. الفكرة إن المدرسة هي اللي بتتغيّر عشان تناسب الجميع، مش الطالب اللي يحاول يناسبها.',
  ),
  GlossaryTerm(
    id: 'special-needs',
    term: 'ذوي الاحتياجات الخاصة',
    english: 'Special Needs',
    group: GlossaryGroup.education,
    aliases: ['ذوو الاحتياجات الخاصة', 'الاحتياجات الخاصة'],
    short: 'الأشخاص اللي محتاجين دعم أو تسهيلات إضافية في التعليم والحياة.',
    body: 'مصطلح بيشمل الأشخاص اللي محتاجين دعم أو تسهيلات إضافية في التعليم أو الحياة بسبب إعاقة أو اضطراب أو صعوبة تعلم، وبعض التعريفات بتضم الموهوبين كمان. وفيه نقاش على أنسب مصطلح؛ كتير بيفضّلوا «ذوي الإعاقة» لأنها الصيغة اللي بتستخدمها اتفاقية الأمم المتحدة لحقوق الأشخاص ذوي الإعاقة.',
  ),
  GlossaryTerm(
    id: 'educational-technology',
    term: 'تكنولوجيا التعليم',
    english: 'Educational Technology',
    group: GlossaryGroup.education,
    aliases: ['تكنولوجيا تعليم'],
    short: 'استخدام الوسائل والأدوات الرقمية بشكل مدروس لتحسين التعلم.',
    body: 'تصميم واستخدام الأدوات والوسائط (رقمية وغير رقمية) بشكل مدروس عشان التعلم يبقى أسهل وأعمق. مش معناها إدخال أجهزة في الفصل وخلاص، المهم الفهم والتصميم المناسب للمتعلم.',
  ),
  GlossaryTerm(
    id: 'udl',
    term: 'التصميم الشامل للتعلم',
    english: 'Universal Design for Learning (UDL)',
    group: GlossaryGroup.education,
    aliases: ['التصميم الشامل للتعليم', 'UDL'],
    short: 'نصمّم الدرس من البداية بحيث يناسب أكبر عدد من المتعلمين.',
    body: 'إطار لتصميم الدروس من أول لحظة بحيث تناسب أكبر عدد من المتعلمين، بدل ما نعدّل لكل واحد بعد كده. فكرته الأساسية إننا نقدّم المعلومة بأكتر من طريقة (مكتوب ومسموع ومصوّر)، ونسيب الطالب يعبّر عن فهمه بأكتر من طريقة، ونحفّزه بأكتر من أسلوب.',
  ),
  GlossaryTerm(
    id: 'iep',
    term: 'الخطة التربوية الفردية',
    english: 'Individualized Education Program (IEP)',
    group: GlossaryGroup.education,
    aliases: ['الخطة التعليمية الفردية', 'IEP'],
    short: 'خطة مكتوبة لطالب معين فيها أهدافه والدعم اللي محتاجه.',
    body: 'خطة مكتوبة بتتعمل لطالب معين من ذوي الاحتياجات الخاصة، فيها أهدافه التعليمية، والدعم والتسهيلات اللي محتاجها، وإزاي هيتقاس تقدمه. بيشارك في وضعها المعلم والأخصائي وولي الأمر.',
  ),
  GlossaryTerm(
    id: 'early-intervention',
    term: 'التدخل المبكر',
    english: 'Early Intervention',
    group: GlossaryGroup.education,
    short: 'دعم الطفل بأسرع وقت لما يظهر عنده تأخر أو إعاقة.',
    body: 'خدمات تأهيلية وتعليمية وعلاجية بتتقدّم للأطفال في سنواتهم الأولى (غالبًا قبل دخول المدرسة) لما يظهر عندهم تأخر في النمو أو إعاقة. كل ما الدعم بدأ بدري كانت فرصة الطفل في التقدم أكبر.',
  ),

  // ---------- التكنولوجيا المساعدة ----------
  GlossaryTerm(
    id: 'assistive-technology',
    term: 'التكنولوجيا المساعدة',
    english: 'Assistive Technology',
    group: GlossaryGroup.tech,
    aliases: ['تكنولوجيا مساعدة', 'التقنيات المساعدة', 'تقنيات مساعدة'],
    short: 'أي جهاز أو برنامج بيساعد الشخص يعمل حاجة كانت صعبة عليه.',
    body: 'أي جهاز أو برنامج أو أداة بتساعد شخص يعمل حاجة كانت هتبقى صعبة أو مستحيلة عليه بسبب إعاقة أو صعوبة تعلم. بتبدأ من أدوات بسيطة (زي النظارة والعصا) وتوصل لبرامج متقدمة (زي التعرّف على الصوت).',
    example: 'قارئ الشاشة، ولوحة مفاتيح بديلة، وتحويل الكلام لنص، والمعينات السمعية، والكرسي المتحرك.',
  ),
  GlossaryTerm(
    id: 'screen-reader',
    term: 'قارئ الشاشة',
    english: 'Screen Reader',
    group: GlossaryGroup.tech,
    aliases: ['قارئات الشاشة', 'قارئ شاشة'],
    short: 'برنامج بيقرأ اللي على الشاشة بصوت عالٍ.',
    body: 'برنامج بيقرأ بصوت عالٍ (أو بيحوّل لبرايل) كل اللي على الشاشة من نصوص وأزرار وعناوين، وبيستخدمه الأشخاص ذوو الإعاقة البصرية. عشان يشتغل كويس لازم الموقع يكون مكتوب ومصمّم صح: عناوين واضحة ونص بديل للصور.',
    example: 'NVDA وJAWS على الكمبيوتر، وTalkBack على أندرويد، وVoiceOver على آيفون.',
  ),
  GlossaryTerm(
    id: 'braille',
    term: 'برايل',
    english: 'Braille',
    group: GlossaryGroup.tech,
    aliases: ['طريقة برايل', 'خط برايل'],
    short: 'نظام قراءة وكتابة باللمس بنقط بارزة.',
    body: 'نظام قراءة وكتابة باللمس، حروفه نقط بارزة مرتبة في خلايا، بيستخدمه المكفوفون. طوّره الفرنسي لويس برايل سنة ١٨٢٤ وهو في الخامسة عشرة. ممكن يتقرأ من ورق مطبوع أو من شاشة برايل إلكترونية بتتوصّل بالكمبيوتر.',
  ),
  GlossaryTerm(
    id: 'audio-description',
    term: 'الوصف الصوتي',
    english: 'Audio Description',
    group: GlossaryGroup.tech,
    short: 'شرح صوتي لما بيحصل على الشاشة لمن مش بيشوف.',
    body: 'شرح صوتي بيتضاف للفيديو أو الفيلم أو العرض، بيوصف اللي بيحصل على الشاشة (الأماكن والحركات وتعابير الوجه) في الفواصل بين الحوار، عشان الشخص اللي مش بيشوف يفهم المشهد كامل.',
  ),
  GlossaryTerm(
    id: 'sign-language',
    term: 'لغة الإشارة',
    english: 'Sign Language',
    group: GlossaryGroup.tech,
    aliases: ['لغة إشارة', 'لغة الاشارة'],
    short: 'لغة كاملة بحركات اليدين وتعابير الوجه، بيستخدمها الصم.',
    body: 'لغة كاملة قائمة بذاتها، بتعتمد على حركات اليدين وتعابير الوجه ووضع الجسم، وبيستخدمها الصم وضعاف السمع للتواصل. مش نسخة بالإيد من اللغة العربية، ولكل بلد لغة إشارة خاصة بيها بتختلف عن غيرها.',
  ),

  // ---------- صعوبات واضطرابات ----------
  GlossaryTerm(
    id: 'learning-difficulties',
    term: 'صعوبات التعلم',
    english: 'Learning Disabilities',
    group: GlossaryGroup.conditions,
    aliases: ['صعوبات التعلّم', 'صعوبة التعلم', 'صعوبة التعلّم'],
    short: 'صعوبة واضحة في القراءة أو الكتابة أو الحساب رغم ذكاء طبيعي.',
    body: 'اضطرابات في طريقة معالجة المخ للمعلومات بتخلّي الطفل يواجه صعوبة واضحة في القراءة أو الكتابة أو الحساب، رغم إن ذكاءه عادي أو أعلى من العادي. مش سببها ضعف الذكاء ولا الإهمال ولا قلة التعليم. والأسلوب المناسب والتكنولوجيا المساعدة بيفرقوا معاه جدًا.',
    example: 'عسر القراءة (الديسلكسيا)، وعسر الكتابة، وعسر الحساب.',
  ),
  GlossaryTerm(
    id: 'autism',
    term: 'اضطراب التوحد',
    english: 'Autism Spectrum Disorder (ASD)',
    group: GlossaryGroup.conditions,
    aliases: ['اضطراب طيف التوحد', 'طيف التوحد', 'التوحد'],
    short: 'اضطراب نمائي بيأثر على التواصل والتفاعل الاجتماعي.',
    body: 'اضطراب نمائي عصبي بيظهر في الطفولة المبكرة، وبيأثر على التواصل والتفاعل الاجتماعي، وبيصاحبه سلوكيات واهتمامات متكررة أو محدودة. اتسمّى «طيف» لأن أعراضه وشدته بتختلف جدًا من شخص لشخص: فيه ناس محتاجة دعم كبير وفيه ناس بتعيش وتشتغل باستقلالية. مش مرض، ومش سببه التربية. والتدخل المبكر والدعم المناسب بيحسّنوا فرص الطفل.',
  ),
  GlossaryTerm(
    id: 'dyslexia',
    term: 'عسر القراءة',
    english: 'Dyslexia',
    group: GlossaryGroup.conditions,
    aliases: ['الديسلكسيا', 'ديسلكسيا'],
    short: 'صعوبة في التعرّف على الكلمات وربط الحروف بأصواتها.',
    body: 'نوع من صعوبات التعلم بيخلّي التعرّف على الكلمات وربط الحروف بأصواتها صعب، فالقراءة والتهجئة بتبقى بطيئة ومجهدة، رغم إن الذكاء طبيعي. مش بسبب ضعف النظر ولا قلة المذاكرة.',
  ),
  GlossaryTerm(
    id: 'adhd',
    term: 'اضطراب فرط الحركة وتشتت الانتباه',
    english: 'ADHD',
    group: GlossaryGroup.conditions,
    aliases: ['فرط الحركة وتشتت الانتباه', 'تشتت الانتباه', 'ADHD'],
    short: 'صعوبة مستمرة في تركيز الانتباه أو نشاط زائد واندفاعية.',
    body: 'اضطراب نمائي عصبي بيظهر في صعوبة مستمرة في تركيز الانتباه، أو نشاط زائد واندفاعية أكتر من المتوقع لسن الطفل، وبيأثر على الدراسة والحياة اليومية. مش معناه إن الطفل مش مهذّب أو كسول، والتشخيص بيعمله مختص.',
  ),
];

GlossaryTerm? glossaryById(String id) {
  for (final t in allGlossary) {
    if (t.id == id) return t;
  }
  // لو صفحة تانية بتنادي بـ id قديم من kGlossary بعد ما المصطلح اتنقل لقاعدة البيانات بـ uuid
  for (final k in kGlossary) {
    if (k.id == id) {
      final key = normalizeArabic(k.term.trim());
      for (final c in _custom) {
        if (normalizeArabic(c.term.trim()) == key) return c;
      }
      return k;
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// محرّك التعرّف على المصطلحات في النص
// ---------------------------------------------------------------------------

/// مكان مصطلح جوه نص: [start, end) هو الكلمة زي ما اتكتبت (بما فيها «ب» أو «ل» اللي قبلها)
class GlossaryHit {
  const GlossaryHit(this.start, this.end, this.term);
  final int start, end;
  final GlossaryTerm term;
}

const _marks = r'[\u064B-\u0652\u0640]*'; // تشكيل وتطويل
const _letter = r'\u0621-\u064A'; // حروف عربية (من غير التشكيل)

String _charPattern(String ch) {
  switch (ch) {
    case 'ا':
    case 'أ':
    case 'إ':
    case 'آ':
      return '[اأإآ]';
    case 'ي':
    case 'ى':
      return '[يى]';
    case 'ة':
    case 'ه':
      return '[ةه]';
    case ' ':
      return r'\s+';
    default:
      return RegExp.escape(ch);
  }
}

bool _isArabic(String c) => c.codeUnitAt(0) >= 0x0621 && c.codeUnitAt(0) <= 0x064A;

/// نمط صيغة واحدة: بيقبل «ال»/«بال»/«لل»/«وال»… قبلها، وأي تشكيل بين الحروف
String _aliasPattern(String alias) {
  final a = alias.trim();
  final sb = StringBuffer();
  if (a.startsWith('ال')) {
    final stem = a.substring(2);
    sb.write('[وف]?(?:[بك]?ال|لل)$_marks'); // الـ / بالـ / كالـ / للـ (+ و أو ف قبلها)
    for (final r in stem.runes) {
      sb
        ..write(_charPattern(String.fromCharCode(r)))
        ..write(_marks);
    }
  } else {
    if (a.isNotEmpty && _isArabic(a[0])) sb.write('[وفبلك]?');
    for (final r in a.runes) {
      sb
        ..write(_charPattern(String.fromCharCode(r)))
        ..write(_marks);
    }
  }
  return sb.toString();
}

class _Matcher {
  _Matcher(this.term) {
    final forms = <String>{term.term, ...term.aliases}.toList()..sort((a, b) => b.length.compareTo(a.length)); // الأطول أولًا
    // (^|غير حرف عربي) قبل الكلمة، و(مش بعدها حرف عربي) عشان منقطعش جزء من كلمة أطول
    regex = RegExp('(^|[^$_letter])(${forms.map(_aliasPattern).join('|')})(?![$_letter])', caseSensitive: false);
  }
  final GlossaryTerm term;
  late final RegExp regex;
}

// المصطلحات اللي اتضافت من المشرف/الرئيس (AppController بيحدّثها من قاعدة البيانات)
List<GlossaryTerm> _custom = const [];
List<_Matcher>? _matchersCache;

/// كل المصطلحات: اللي جوه الكود (وبتستبدلها نسخة قاعدة البيانات لو نفس الاسم) وبعدها أي مصطلح جديد من الأدمن
List<GlossaryTerm> get allGlossary {
  final customByTerm = <String, GlossaryTerm>{};
  for (final t in _custom) {
    final key = normalizeArabic(t.term.trim());
    if (key.isNotEmpty) customByTerm[key] = t;
  }
  return [
    for (final t in kGlossary)
      customByTerm.remove(normalizeArabic(t.term.trim())) ?? t,
    ...customByTerm.values,
  ];
}

/// اللي اتضافت من الأدمن بس
List<GlossaryTerm> get customGlossary => _custom;

/// بتحدّث مصطلحات الأدمن، وبتخلّي المحرّك يلقط الجديد في كل النصوص
void setCustomGlossary(List<GlossaryTerm> terms) {
  _custom = List.unmodifiable(terms);
  _matchersCache = null;
}

List<_Matcher> get _matchers => _matchersCache ??= _buildMatchers();

List<_Matcher> _buildMatchers() {
  final out = <_Matcher>[];
  for (final t in allGlossary) {
    if (t.term.trim().isEmpty) continue;
    try {
      out.add(_Matcher(t));
    } catch (_) {} // مصطلح كتابته بتكسر الـregex: منقطعش بسببه باقي القاموس
  }
  return out;
}

/// بيرجّع أول ظهور لكل مصطلح في [text] (من غير تداخل)، مرتّبين بمكانهم.
/// [skip] = مصطلحات اتربطت قبل كده في نفس الفقرة (عشان منشدّش الكلام بخطوط كتير).
List<GlossaryHit> findGlossaryTerms(String text, {Set<String> skip = const {}}) {
  if (text.isEmpty) return const [];
  final hits = <GlossaryHit>[];
  for (final m in _matchers) {
    if (skip.contains(m.term.id)) continue;
    final match = m.regex.firstMatch(text);
    if (match == null) continue;
    final lead = match.group(1)!.length;
    hits.add(GlossaryHit(match.start + lead, match.end, m.term));
  }
  hits.sort((a, b) => a.start != b.start ? a.start.compareTo(b.start) : (b.end - b.start).compareTo(a.end - a.start));
  final out = <GlossaryHit>[];
  var cursor = 0;
  for (final h in hits) {
    if (h.start < cursor) continue; // متداخل مع اللي قبله
    out.add(h);
    cursor = h.end;
  }
  return out;
}

/// تبسيط عربي للبحث: من غير تشكيل، وألفات وياءات وتاءات مربوطة موحّدة
String normalizeArabic(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    if ((r >= 0x064B && r <= 0x0652) || r == 0x0640) continue;
    b.write(switch (c) {
      'أ' || 'إ' || 'آ' => 'ا',
      'ى' => 'ي',
      'ة' => 'ه',
      _ => c,
    });
  }
  return b.toString();
}

/// هل المصطلح بيطابق كلمة البحث (في الاسم أو الصيغ التانية أو الإنجليزي أو الشرح)
bool glossaryMatches(GlossaryTerm t, String query) {
  final q = normalizeArabic(query.trim());
  if (q.isEmpty) return true;
  final hay = normalizeArabic([t.term, ...t.aliases, t.english ?? '', t.short, t.body].join(' '));
  return hay.contains(q);
}