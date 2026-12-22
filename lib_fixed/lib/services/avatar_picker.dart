// اختيار صورة الحساب من الجهاز وتجهيزها: قصّ مربّع من النص + تصغير (حد أقصى ٣٢٠ بكسل) + PNG،
// عشان تترفع بسرعة وتاخد مساحة قليلة. بيشتغل على أندرويد وويندوز والويب (مكتبة image_picker اللي في pubspec).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

import 'backend.dart';

const int kAvatarPx = 320;
const int _kPickedMaxBytes = 20 * 1024 * 1024; // أكبر ملف نقبل نقراه (قبل التصغير)

/// بيفتح نافذة اختيار الصور. بيرجّع null لو المستخدم قفلها من غير ما يختار.
/// بيرمي BackendException('size') لو الملف كبير أوي، وBackendException('type') لو مش صورة نقدر نقراها.
Future<UploadFile?> pickAvatar() async {
  final picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2048,
    maxHeight: 2048,
    imageQuality: 92,
  );
  if (picked == null) return null;
  if (await picked.length() > _kPickedMaxBytes) throw const BackendException('size');
  return prepareAvatar(await picked.readAsBytes());
}

/// قصّ مربّع من نص الصورة وتصغيرها. بيرمي BackendException('type') لو الملف مش صورة مدعومة.
Future<UploadFile> prepareAvatar(List<int> source) async {
  try {
    final bytes = source is Uint8List ? source : Uint8List.fromList(source);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        // نصغّر بحيث الضلع الأقصر يبقى ٣٢٠ (ومن غير ما نكبّر صورة صغيرة)
        final k = math.min(1.0, kAvatarPx / math.min(w, h));
        return ui.TargetImageSize(
          width: math.max(1, (w * k).round()),
          height: math.max(1, (h * k).round()),
        );
      },
    );
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final side = math.min(img.width, img.height);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH((img.width - side) / 2, (img.height - side) / 2, side.toDouble(), side.toDouble()),
      ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final squared = await recorder.endRecording().toImage(side, side);
    final data = await squared.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    squared.dispose();
    codec.dispose();
    if (data == null) throw const BackendException('type');
    return UploadFile('avatar.png', data.buffer.asUint8List());
  } on BackendException {
    rethrow;
  } catch (_) {
    throw const BackendException('type');
  }
}