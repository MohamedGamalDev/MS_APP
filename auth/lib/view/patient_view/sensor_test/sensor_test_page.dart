import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SensorTestPage extends StatefulWidget {
  const SensorTestPage({super.key});

  @override
  State<SensorTestPage> createState() => _SensorTestPageState();
}

class _SensorTestPageState extends State<SensorTestPage> {
  StreamSubscription<Position>? _gpsSubscription;
  Position? _lastPosition;

  double _totalDistanceMeters = 0.0;
  double _realSpeedMetersPerSecond = 0.0; // السرعة الحقيقية بالمتر ع الثانية
  int _remainingSeconds = 120; // دقيقتين للاختبار (120 ثانية)

  Timer? _timer;
  bool _isStarted = false;
  bool _isFinished = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _requestPermissionInitially();
  }

  Future<void> _requestPermissionInitially() async {
    await Geolocator.requestPermission();
  }

  void _startTestProcess() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar('الرجاء سحب شريط الإشعارات وتفعيل "الموقع الجغرافي / GPS" في هاتفك أولاً.');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showSnackBar('تم رفض صلاحية الموقع. لا يمكن بدء الاختبار بدونها.');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showSnackBar('صلاحية الموقع مرفوضة تماماً. يرجى تفعيلها يدوياً من إعدادات الهاتف.');
        return;
      }

      setState(() {
        _isStarted = true;
        _isFinished = false;
        _totalDistanceMeters = 0.0;
        _realSpeedMetersPerSecond = 0.0;
        _lastPosition = null;
        _remainingSeconds = 120;
      });

      const LocationSettings locationSettings = LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 1,
      );

      _gpsSubscription = Geolocator.getPositionStream(locationSettings: locationSettings).listen(
            (Position position) {
          if (!mounted || !_isStarted) return;

          if (position.accuracy > 25.0) return;

          setState(() {
            if (_lastPosition != null) {
              double distanceBetween = Geolocator.distanceBetween(
                _lastPosition!.latitude,
                _lastPosition!.longitude,
                position.latitude,
                position.longitude,
              );

              if (distanceBetween > 1.2) {
                _totalDistanceMeters += distanceBetween;
                _lastPosition = position;
              }
            } else {
              _lastPosition = position;
            }
          });
        },
        onError: (error) {
          print("GPS Stream Error: $error");
          _stopTestProcess();
          _showSnackBar('فقد الاتصال بالـ GPS. تأكد من وجودك في مكان مفتوح.');
        },
      );

      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            if (_remainingSeconds > 0) {
              _remainingSeconds--;
            } else {
              _stopTestProcess();
            }
          });
        }
      });

    } catch (e) {
      print("CRITICAL ERROR: $e");
      _showSnackBar('حدث خطأ أثناء تشغيل المستشعر. تأكد من تفعيل الموقع.');
      setState(() {
        _isStarted = false;
      });
    }
  }

  void _stopTestProcess() {
    _timer?.cancel();
    _gpsSubscription?.cancel();

    setState(() {
      _isStarted = false;
      _isFinished = true;
      if (_totalDistanceMeters > 0) {
        _realSpeedMetersPerSecond = _totalDistanceMeters / 120.0;
      } else {
        _realSpeedMetersPerSecond = 0.0;
      }
    });
  }

  // 🔥 الدالة الشاملة: رفع النتائج + سجل التاريخ + إشعار + قفل الحالة
  Future<void> _saveAndCloseTest() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isUploading = true);

    try {
      DocumentSnapshot profile = await FirebaseFirestore.instance.collection('profiles').doc(user.uid).get();
      String patientName = "مريض";
      String doctorUid = "";

      if (profile.exists && profile.data() != null) {
        final data = profile.data() as Map<String, dynamic>;
        patientName = data['name'] ?? "مريض";
        doctorUid = data['doctorUid'] ?? "";
      }

      await FirebaseFirestore.instance.collection('evaluations').doc(user.uid).set({
        'patientName': patientName,
        'patientUid': user.uid,
        'doctorUid': doctorUid,
        'lastUpdated': FieldValue.serverTimestamp(),
        'testResults': {
          'Walking_Sensor': {
            'distance_meters': _totalDistanceMeters.toStringAsFixed(2),
            'speed_m_per_sec': _realSpeedMetersPerSecond.toStringAsFixed(2),
            'duration_seconds': 120,
            'type': 'GPS_Tracking'
          }
        }
      }, SetOptions(merge: true));

      await FirebaseFirestore.instance.collection('evaluations_history').add({
        'patientUid': user.uid,
        'patientName': patientName,
        'doctorUid': doctorUid,
        'testName': 'Walking Sensor (GPS Tracking)',
        'score': 'المسافة: ${_totalDistanceMeters.toStringAsFixed(1)}م | السرعة: ${_realSpeedMetersPerSecond.toStringAsFixed(2)}م/ث',
        'timestamp': FieldValue.serverTimestamp(),
      });

      if (doctorUid.isNotEmpty) {
        await FirebaseFirestore.instance.collection('notifications').add({
          'doctorUid': doctorUid,
          'patientUid': user.uid,
          'patientName': patientName,
          'message': 'أتم المريض $patientName اختبار المشي الحقيقي (GPS) بنجاح.',
          'time': FieldValue.serverTimestamp(),
          'isRead': false,
        });
      }

      await FirebaseFirestore.instance.collection('profiles').doc(user.uid).update({
        'testsStatus.SensorTest': false,
      });

      debugPrint("Sensor Test Data Submitted, Logged in History, Notified, and Locked Successfully.");

      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("Error in Sensor Test final submission: $e");
      _showSnackBar('حدث خطأ أثناء الإرسال، يرجى المحاولة مرة أخرى.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Roboto', fontSize: 14)),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('اختبار المشي والتتبع', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.black87,
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.blueGrey.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 4))],
                ),
                child: Column(
                  children: [
                    Icon(
                      _isFinished ? Icons.check_circle_rounded : (_isStarted ? Icons.directions_walk_rounded : Icons.play_circle_outline_rounded),
                      size: 72,
                      color: _isFinished ? Colors.green.shade600 : (_isStarted ? Colors.blue.shade600 : Colors.blueGrey.shade400),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isFinished ? "ممتاز! اكتمل الاختبار بنجاح" : (_isStarted ? "جاري احتساب خطواتك الآن..." : "اضغط على زر البدء واستعد للمشي"),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        _buildStatCard("المسافة المقطوعة", "${_totalDistanceMeters.toStringAsFixed(1)} متر", Icons.straighten_rounded, Colors.blue.shade700),
                        const SizedBox(width: 12),
                        _buildStatCard(
                            "الزمن المتبقي",
                            "${_remainingSeconds ~/ 60}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}",
                            Icons.timer_outlined,
                            Colors.orange.shade700
                        ),
                      ],
                    ),

                    if (_isFinished) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.speed_rounded, color: Colors.green.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              "سرعتك الحقيقية: ${_realSpeedMetersPerSecond.toStringAsFixed(2)} متر / ثانية",
                              style: TextStyle(color: Colors.green.shade800, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ]
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.blue.withOpacity(0.12)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Colors.blue.shade700, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              "تعليمات هامة للاختبار:",
                              style: TextStyle(color: Colors.blue.shade900, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildInstructionRow("1", "يرجى التواجد في مكان مفتوح بالخارج (مثل حديقة أو ممر طولي مستقيم)."),
                        _buildInstructionRow("2", "ضع الهاتف في جيبك أو أمسكه بثبات في يدك بشكل مريح أثناء السير."),
                        _buildInstructionRow("3", "امشِ بخطواتك الطبيعية والمعتادة دون تسرع بمجرد الضغط على زر البدء."),
                        _buildInstructionRow("4", "تجنب الالتفاف الحاد والمفاجئ للحصول على أدق نتيجة تتبع طبي."),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              if (!_isStarted && !_isFinished)
                _buildActionButton("ابدأ اختبار المشي الآن", Icons.play_arrow_rounded, Colors.blue.shade600, _startTestProcess),
              if (_isStarted)
                _buildActionButton("جاري حساب المسير تلقائياً...", Icons.sync, Colors.grey.shade500, null),
              if (_isFinished)
                _buildActionButton(
                    _isUploading ? "جاري إرسال بياناتك..." : "إرسال النتائج إلى الطبيب المتابع",
                    Icons.cloud_upload_rounded,
                    Colors.green.shade600,
                    _isUploading ? null : _saveAndCloseTest
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color accentColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.blueGrey.withOpacity(0.08)),
        ),
        child: Column(
          children: [
            Icon(icon, color: accentColor, size: 24),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructionRow(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Colors.blue.shade200,
            child: Text(number, style: TextStyle(color: Colors.blue.shade900, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.black87, fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, Color color, VoidCallback? onPressed) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 1,
      ),
      onPressed: onPressed,
      icon: onPressed == null && (_isStarted || _isUploading)
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
          : Icon(icon, color: Colors.white, size: 24),
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _gpsSubscription?.cancel();
    super.dispose();
  }
}