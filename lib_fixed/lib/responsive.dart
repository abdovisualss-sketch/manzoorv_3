// نقاط التحوّل. القرار بعرض الشاشة (مش بنوع الجهاز)، وبنفس الأرقام اللي باقي التطبيق بيستخدمها:
//   موبايل: ٧٦٠ أو أقل (compact في الهيدر وباقي الشاشات)
//   ديسكتوب: ١٠٠٠ فأكتر (wideNav في الهيدر)
import 'package:material_ui/material_ui.dart';

class Bp {
  const Bp._();

  /// أقصى عرض يتحسب موبايل
  static const double mobileMax = 760;

  /// من هنا ديسكتوب
  static const double desktop = 1000;
}

enum ScreenSize { mobile, tablet, desktop }

ScreenSize screenSizeOf(double width) {
  if (width >= Bp.desktop) return ScreenSize.desktop;
  if (width > Bp.mobileMax) return ScreenSize.tablet;
  return ScreenSize.mobile;
}

extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize => screenSizeOf(MediaQuery.sizeOf(this).width);
  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;

  /// بيختار قيمة حسب الحجم. لو tablet مش متحددة بياخد mobile، ولو desktop مش متحددة بياخد tablet.
  ///   final cols = context.pick(mobile: 1, tablet: 2, desktop: 3);
  T pick<T>({required T mobile, T? tablet, T? desktop}) {
    return switch (screenSize) {
      ScreenSize.desktop => desktop ?? tablet ?? mobile,
      ScreenSize.tablet => tablet ?? mobile,
      ScreenSize.mobile => mobile,
    };
  }
}

/// AppShell بيقول للصفحات إن فيه شريط سفلي (الهيدر بيستخدمها عشان يشيل الجرس والحساب المكرّرين)
class ShellInfo extends InheritedWidget {
  const ShellInfo({super.key, required this.bottomBar, required super.child});
  final bool bottomBar;

  static bool bottomBarOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellInfo>()?.bottomBar ?? false;

  @override
  bool updateShouldNotify(ShellInfo old) => old.bottomBar != bottomBar;
}
