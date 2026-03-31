import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../services/groq_service.dart';
import '../services/tts_service.dart';
import '../services/camera_service.dart';
import '../services/location_service.dart';

// ⚠️ PASTE YOUR GROQ API KEY HERE (get it free at console.groq.com)
const String kGroqApiKey = '';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final CameraService _cameraService = CameraService();
  final TtsService _tts = TtsService();
  final LocationService _locationService = LocationService();
  late final GroqService _groq;

  bool _ready = false;
  bool _isScanning = false;
  bool _isLocating = false;
  bool _autoMode = false;
  String _lastDescription = 'Tap the big button to describe your surroundings.';
  String _lastLocation = 'Tap WHERE AM I to know your location.';
  String _status = 'Ready';
  Timer? _autoTimer;
  DateTime? _lastScanTime;

  static const int _minSecondsBetweenScans = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _groq = GroqService(apiKey: kGroqApiKey);
    _init();
  }

  Future<void> _init() async {
    await _tts.initialize();
    await _cameraService.initialize();
    if (mounted) setState(() => _ready = true);
    await Future.delayed(const Duration(milliseconds: 600));
    await _tts.speakNow('Vision assistant ready. Tap the big button to detect objects. Tap Where Am I to know your location.');
  }

  // ── Scan for objects ────────────────────────────────────────────────────────

  Future<void> _scan() async {
    if (_isScanning) return;

    if (_lastScanTime != null) {
      final elapsed = DateTime.now().difference(_lastScanTime!).inSeconds;
      if (elapsed < _minSecondsBetweenScans) return;
    }

    setState(() {
      _isScanning = true;
      _status = 'Capturing...';
    });

    await _tts.stop();
    _lastScanTime = DateTime.now();

    final bytes = await _cameraService.captureFrame();
    if (bytes == null) {
      setState(() {
        _lastDescription = 'Camera capture failed. Please try again.';
        _status = 'Error';
        _isScanning = false;
      });
      await _tts.speakNow('Camera error. Please try again.');
      return;
    }

    setState(() => _status = 'Analyzing...');

    final description = await _groq.describeScene(bytes);

    setState(() {
      _lastDescription = description ?? 'Could not analyze. Try again.';
      _status = 'Done';
      _isScanning = false;
    });

    await _tts.speakNow(description ?? 'Could not analyze. Try again.');
  }

  // ── Where Am I ──────────────────────────────────────────────────────────────

  Future<void> _whereAmI() async {
    if (_isLocating) return;

    setState(() {
      _isLocating = true;
      _lastLocation = 'Getting your location...';
    });

    await _tts.speakNow('Getting your location. Please wait.');

    final locationText = await _locationService.getCurrentLocationDescription();

    setState(() {
      _lastLocation = locationText;
      _isLocating = false;
    });

    await _tts.speakNow(locationText);
  }

  // ── Auto mode ───────────────────────────────────────────────────────────────

  void _toggleAutoMode() {
    setState(() => _autoMode = !_autoMode);
    if (_autoMode) {
      _tts.speakNow('Auto mode on. Scanning every 8 seconds.');
      _scan();
      _autoTimer = Timer.periodic(const Duration(seconds: 8), (_) => _scan());
    } else {
      _autoTimer?.cancel();
      _tts.speakNow('Auto mode off.');
    }
  }

  Future<void> _flipCamera() async {
    await _cameraService.flipCamera();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) _autoTimer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _cameraService.initialize().then((_) => setState(() {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoTimer?.cancel();
    _cameraService.dispose();
    _tts.dispose();
    super.dispose();
  }

  // ─── UI ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildCameraPreview(),
            _buildDescriptionCard(),
            _buildLocationCard(),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.remove_red_eye_outlined,
              color: Color(0xFF00E5FF), size: 20),
          const SizedBox(width: 8),
          const Text(
            'VISION ASSISTANT',
            style: TextStyle(
              color: Color(0xFF00E5FF),
              fontWeight: FontWeight.w900,
              fontSize: 15,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(
                color: _isScanning
                    ? Colors.orange
                    : const Color(0xFF00E5FF).withOpacity(0.5),
              ),
              borderRadius: BorderRadius.circular(20),
              color: _isScanning
                  ? Colors.orange.withOpacity(0.1)
                  : const Color(0xFF00E5FF).withOpacity(0.08),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isScanning)
                  const SizedBox(
                    width: 8,
                    height: 8,
                    child: CircularProgressIndicator(
                        strokeWidth: 1.5, color: Colors.orange),
                  )
                else
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF00E5FF),
                    ),
                  ),
                const SizedBox(width: 6),
                Text(
                  _status.toUpperCase(),
                  style: TextStyle(
                    color: _isScanning
                        ? Colors.orange
                        : const Color(0xFF00E5FF),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (!_ready ||
        _cameraService.controller == null ||
        !_cameraService.isInitialized) {
      return const Expanded(
        flex: 3,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                  color: Color(0xFF00E5FF), strokeWidth: 2),
              SizedBox(height: 16),
              Text('Starting camera...',
                  style: TextStyle(color: Colors.white38)),
            ],
          ),
        ),
      );
    }

    return Expanded(
      flex: 3,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _cameraService.controller!.value.previewSize!.height,
                height: _cameraService.controller!.value.previewSize!.width,
                child: CameraPreview(_cameraService.controller!),
              ),
            ),
          ),
          if (_isScanning)
            Container(
              color: Colors.black45,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 56,
                      height: 56,
                      child: CircularProgressIndicator(
                          color: Color(0xFF00E5FF), strokeWidth: 3),
                    ),
                    const SizedBox(height: 14),
                    Text(_status,
                        style: const TextStyle(
                          color: Color(0xFF00E5FF),
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        )),
                  ],
                ),
              ),
            ),
          if (_autoMode)
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('AUTO ON',
                    style: TextStyle(
                        color: Colors.black,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1)),
              ),
            ),
          if (!_isScanning)
            Positioned.fill(
              child: GestureDetector(
                onTap: _scan,
                behavior: HitTestBehavior.translucent,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.remove_red_eye,
                  color: Color(0xFF00E5FF), size: 13),
              const SizedBox(width: 6),
              const Text('OBJECTS DETECTED',
                  style: TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5)),
              const Spacer(),
              GestureDetector(
                onTap: () => _tts.speakNow(_lastDescription),
                child: const Icon(Icons.replay_rounded,
                    color: Colors.white38, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _lastDescription,
            style: const TextStyle(
                color: Colors.white, fontSize: 14, height: 1.6),
          ),
        ],
      ),
    );
  }

  // ── Location card ────────────────────────────────────────────────────────────

  Widget _buildLocationCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1A0F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: Colors.greenAccent, size: 13),
              const SizedBox(width: 6),
              const Text('YOUR LOCATION',
                  style: TextStyle(
                      color: Colors.greenAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5)),
              const Spacer(),
              // Replay location button
              GestureDetector(
                onTap: () => _tts.speakNow(_lastLocation),
                child: const Icon(Icons.replay_rounded,
                    color: Colors.white38, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _isLocating
              ? const Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.greenAccent),
                    ),
                    SizedBox(width: 10),
                    Text('Getting your location...',
                        style: TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                )
              : Text(
                  _lastLocation,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, height: 1.5),
                ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        children: [
          // ── WHERE AM I — big green button ──────────────────────────────────
          GestureDetector(
            onTap: _isLocating ? null : _whereAmI,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: _isLocating
                    ? Colors.white10
                    : Colors.greenAccent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isLocating
                      ? Colors.white24
                      : Colors.greenAccent,
                  width: 1.5,
                ),
                boxShadow: _isLocating
                    ? []
                    : [
                        BoxShadow(
                          color: Colors.greenAccent.withOpacity(0.2),
                          blurRadius: 16,
                          spreadRadius: 1,
                        )
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isLocating
                        ? Icons.hourglass_top_rounded
                        : Icons.location_on_rounded,
                    color: _isLocating ? Colors.white38 : Colors.greenAccent,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _isLocating ? 'LOCATING...' : 'WHERE AM I ?',
                    style: TextStyle(
                      color:
                          _isLocating ? Colors.white38 : Colors.greenAccent,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Bottom row: FLIP | SCAN | AUTO ─────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_cameraService.cameras.length > 1) ...[
                _smallBtn(
                  icon: Icons.flip_camera_android_rounded,
                  label: 'FLIP',
                  color: Colors.white54,
                  onTap: _flipCamera,
                ),
                const SizedBox(width: 14),
              ],

              // Big scan button
              GestureDetector(
                onTap: _isScanning ? null : _scan,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isScanning
                        ? Colors.white10
                        : const Color(0xFF00E5FF).withOpacity(0.15),
                    border: Border.all(
                      color: _isScanning
                          ? Colors.white24
                          : const Color(0xFF00E5FF),
                      width: 2.5,
                    ),
                    boxShadow: _isScanning
                        ? []
                        : [
                            BoxShadow(
                              color: const Color(0xFF00E5FF).withOpacity(0.3),
                              blurRadius: 18,
                              spreadRadius: 2,
                            )
                          ],
                  ),
                  child: Icon(
                    _isScanning
                        ? Icons.hourglass_top_rounded
                        : Icons.camera_alt_rounded,
                    color: _isScanning
                        ? Colors.white38
                        : const Color(0xFF00E5FF),
                    size: 32,
                  ),
                ),
              ),

              const SizedBox(width: 14),
              _smallBtn(
                icon: _autoMode
                    ? Icons.stop_circle_outlined
                    : Icons.loop_rounded,
                label: _autoMode ? 'STOP' : 'AUTO',
                color: _autoMode ? Colors.orange : Colors.white54,
                onTap: _toggleAutoMode,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.08),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5)),
          ],
        ),
      ),
    );
  }
}