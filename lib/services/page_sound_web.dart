// صوت تقليب الصفحة على الموقع: بنولّده لحظيًا بـWeb Audio API (ضوضاء بتتفلتر وتتشكّل زي ورقة بتتقلّب)،
// فمفيش ملف صوت يتحمّل ولا مكتبة تتضاف. كل تقليبة بتختلف شوية عن اللي قبلها عشان متبقاش ميكانيكية.
// لو عايز صوت مسجّل حقيقي بدله: غيّر الدالة playPageFlip بس.
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

const bool kPageSoundSupported = true;

@JS('AudioContext')
extension type _Ctx._(JSObject _) implements JSObject {
  external factory _Ctx();
  external num get currentTime;
  external num get sampleRate;
  external JSObject get destination;
  external String get state;
  external JSPromise<JSAny?> resume();
  external _Buf createBuffer(int channels, int length, num sampleRate);
  external _Src createBufferSource();
  external _Filter createBiquadFilter();
  external _Gain createGain();
}

extension type _Buf._(JSObject _) implements JSObject {
  external void copyToChannel(JSFloat32Array source, int channel);
}

extension type _Param._(JSObject _) implements JSObject {
  external set value(num v);
  external _Param setValueAtTime(num v, num t);
  external _Param linearRampToValueAtTime(num v, num t);
  external _Param exponentialRampToValueAtTime(num v, num t);
}

extension type _Node._(JSObject _) implements JSObject {
  external JSAny? connect(JSObject destination);
}

extension type _Src._(JSObject _) implements _Node {
  external set buffer(_Buf b);
  external _Param get playbackRate;
  external void start([num when, num offset]);
  external void stop([num when]);
}

extension type _Filter._(JSObject _) implements _Node {
  external set type(String t);
  external _Param get frequency;
  external _Param get Q;
}

extension type _Gain._(JSObject _) implements _Node {
  external _Param get gain;
}

final _rng = Random();
_Ctx? _ctx;
_Buf? _noiseBuf;
int _lastMs = 0;

_Ctx _context() => _ctx ??= _Ctx();

// ثانية ضوضاء بيضا نستخدمها كخامة لكل الطبقات
_Buf _noise(_Ctx c) {
  final cached = _noiseBuf;
  if (cached != null) return cached;
  final rate = c.sampleRate.toDouble();
  final n = rate.round();
  final data = Float32List(n);
  for (var i = 0; i < n; i++) {
    data[i] = _rng.nextDouble() * 2 - 1;
  }
  final b = c.createBuffer(1, n, rate);
  b.copyToChannel(data.toJS, 0);
  return _noiseBuf = b;
}

/// طبقة صوت: ضوضاء ← فلتر ← مستوى، بتبدأ عند [at] وتخلص عند [at + len]
/// [shape] بيظبط مستوى الصوت على الزمن، و[sweep] بيحرّك تردد الفلتر من [from] لـ[to]
void _layer(
  _Ctx c, {
  required String filter,
  required double from,
  required double to,
  required double q,
  required double at,
  required double len,
  required void Function(_Param gain, double t0) shape,
}) {
  final src = c.createBufferSource();
  src.buffer = _noise(c);
  final f = c.createBiquadFilter();
  f.type = filter;
  f.Q.value = q;
  f.frequency.setValueAtTime(from, at);
  if (to != from) f.frequency.exponentialRampToValueAtTime(to, at + len);
  final g = c.createGain();
  g.gain.setValueAtTime(0.0001, at);
  shape(g.gain, at);
  src.connect(f);
  f.connect(g);
  g.connect(c.destination);
  src.start(at, _rng.nextDouble() * 0.6); // نقطة بداية عشوائية في الضوضاء: كل مرة تختلف
  src.stop(at + len + 0.02);
}

/// بيشغّل صوت تقليب صفحة. آمن: لو المتصفح مش بيدعم الصوت أو منعه، بيسكت ومبيوقفش القارئ.
void playPageFlip() {
  try {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastMs < 90) return; // السلايدر أو الضغط السريع: ميعملش رشق أصوات
    _lastMs = nowMs;

    final c = _context();
    if (c.state == 'suspended') c.resume(); // المتصفح بيوقف الصوت لحد أول تفاعل من المستخدم
    final t0 = c.currentTime.toDouble() + 0.01;
    final v = 0.9 + _rng.nextDouble() * 0.2; // تنويع بسيط في السرعة والحدّة
    final d = 0.26 * v; // مدة السحبة

    // حفّة ورق هادية: طبقة واحدة بتعلى وتنزل بالراحة
    _layer(c, filter: 'lowpass', from: 1200 * v, to: 2600 * v, q: 0.5, at: t0, len: d, shape: (g, t) {
      g.linearRampToValueAtTime(0.12, t + d * 0.4);
      g.exponentialRampToValueAtTime(0.001, t + d);
    });
  } catch (_) {
    // الصوت إضافة بس: أي مشكلة فيه تتجاهل
  }
}
