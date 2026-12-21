// صوت تقليب الصفحة: على الموقع بيتولّد بـWeb Audio من غير أي ملف صوت أو مكتبة.
// على باقي المنصات (أندرويد/ويندوز) مفيش صوت لسه (page_sound_stub.dart ما بيعملش حاجة).
export 'page_sound_stub.dart' if (dart.library.js_interop) 'page_sound_web.dart';
