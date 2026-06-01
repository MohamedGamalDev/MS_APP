import 'package:auth/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart'; // لإزالة شاشة البداية الأصلية

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late Future<void> _firebaseInitFuture;

  @override
  void initState() {
    super.initState();
    // نبدأ تهيئة الفايربيز فوراً في الخلفية لتسريع الدخول
    _firebaseInitFuture = Firebase.initializeApp();

    // 🌟 ننتظر رسم أول إطار للفلاتر بالكامل قبل إزالة شاشة النظام الأصلية البيضاء
    // ده بيضمن إن الانتقال يكون ناعم جداً وبدون أي وميض أسود!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove(); // إزالة شاشة النظام الأصلية البيضاء الآن
      _navigateToHome();
    });
  }

  void _navigateToHome() async {
    // 🌟 ننتظر تهيئة الفايربيز بالكامل أولاً
    await _firebaseInitFuture;

    // 🌟 نضمن ظهور شاشة البداية المتحركة للعين لمدة 5.5 ثانية كاملة
    // المؤقت بيبدأ فقط بعد ما الشاشة تظهر فعلياً للمستخدم ليستمتع بالأنيميشن!
    await Future.delayed(const Duration(milliseconds: 5500));

    if (!mounted) return;

    // انتقال سينمائي ناعم (Fade Transition) لمنع القفز البصري المفاجئ
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const AuthWrapper(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 1000), // ثانية ليكون الانتقال ناعم جداً
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF2563EB), // الأزرق المشرق والمنعش المريح للعين (نفس الصورة تماماً)
              Color(0xFF1CD1A1), // الأخضر الزمردي الخلّاب المهدئ للأعصاب (نفس الصورة تماماً)
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        child: Stack(
          children: [
            // 🌟 توهج دائري ناعم جداً وخافت في الخلفية بلون أبيض شفاف ليعطي عمق للوجو
            Positioned(
              top: size.height * 0.25,
              left: size.width * 0.15,
              right: size.width * 0.15,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.1),
                      blurRadius: 100,
                      spreadRadius: 30,
                    ),
                  ],
                ),
              ),
            ),

            // 🌟 المحتوى المركزي
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 1️⃣ لوجو التطبيق بظلال بيضاء ناعمة مريحة للأعصاب تبرز في التدرج
                  Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.3), // هالة بيضاء ناعمة
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                        BoxShadow(
                          color: const Color(0xFF0F1A2A).withValues(alpha: 0.15), // ظل خفيف للعمق
                          blurRadius: 40,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  )
                      .animate()
                      .fadeIn(duration: 1000.ms, curve: Curves.easeOut)
                      .scale(
                    begin: const Offset(0.7, 0.7),
                    end: const Offset(1.0, 1.0),
                    duration: 1300.ms,
                    curve: Curves.easeOutBack,
                  )
                      .then() // حركة نبض بطيئة جداً ومريحة للأعصاب لتقليل الإجهاد البصري
                      .animate(onPlay: (controller) => controller.repeat(reverse: true))
                      .scale(
                    begin: const Offset(1.0, 1.0),
                    end: const Offset(1.025, 1.025),
                    duration: 2500.ms,
                    curve: Curves.easeInOut,
                  ),

                  const SizedBox(height: 40),

                  // 2️⃣ اسم التطبيق: يظهر بحركة صعود وتلاشي ناعمة ولون أبيض ناصع مع تباين ممتاز
                  const Text(
                    "رعاية التصلب المتعدد",
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                      shadows: [
                        Shadow(
                          color: Colors.black26,
                          offset: Offset(0, 4),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 600.ms, duration: 900.ms)
                      .slideY(begin: 0.2, end: 0.0, curve: Curves.easeOutCubic),

                  const SizedBox(height: 12),

                  // 3️⃣ الشعار الترحيبى باللون الأبيض الشفاف الأنيق جداً للتباين المريح للعين
                  const Text(
                    "معاً نتابع صحتك",
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white70, // أبيض شفاف مريح وذو تباين عالٍ
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.5,
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 1100.ms, duration: 900.ms)
                      .slideY(begin: 0.3, end: 0.0, curve: Curves.easeOutCubic),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}