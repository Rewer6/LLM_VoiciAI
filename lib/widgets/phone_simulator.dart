import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:window_manager/window_manager.dart';

class PhoneSimulator extends StatefulWidget {
  final Widget child;
  const PhoneSimulator({super.key, required this.child});

  static const double screenW = 390.0;
  static const double screenH = 844.0;

  @override
  State<PhoneSimulator> createState() => _PhoneSimulatorState();
}

class _PhoneSimulatorState extends State<PhoneSimulator> {
  String _time = '';
  Timer? _timer;

  static const double _sw = PhoneSimulator.screenW;
  static const double _sh = PhoneSimulator.screenH;
  static const double _bh = 16.0;
  static const double _bv = 14.0;
  static const double _cr = 46.0;
  static const double _fr = 52.0;

  @override
  void initState() {
    super.initState();
    _updateTime();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _updateTime());
  }

  void _updateTime() {
    final now = DateTime.now();
    setState(() {
      _time =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.transparent,
      child: Center(
        child: SizedBox(
          width: _sw + _bh * 2,
          height: _sh + _bv * 2,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── Phone body ──────────────────────────────────────
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF2C2C2E),
                        Color(0xFF1C1C1E),
                        Color(0xFF111113),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(_fr),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.85),
                        blurRadius: 60,
                        spreadRadius: 8,
                      ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.06),
                        blurRadius: 1,
                        offset: const Offset(0, -1),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Screen ──────────────────────────────────────────
              Positioned(
                left: _bh,
                top: _bv,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_cr),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: const Size(_sw, _sh),
                      padding: const EdgeInsets.only(top: 50, bottom: 34),
                      viewPadding: const EdgeInsets.only(top: 50, bottom: 34),
                      viewInsets: EdgeInsets.zero,
                    ),
                    child: SizedBox(
                      width: _sw,
                      height: _sh,
                      child: widget.child,
                    ),
                  ),
                ),
              ),

              // ── Status bar overlay (time + icons) ───────────────
              Positioned(
                left: _bh,
                top: _bv,
                child: Container(
                  width: _sw,
                  height: 50,
                  color: Pallete.backgroundColor,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    child: Row(
                      children: [
                        Text(
                          _time,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Cera Pro',
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.signal_cellular_alt,
                            color: Colors.white, size: 16),
                        const SizedBox(width: 4),
                        const Icon(Icons.wifi, color: Colors.white, size: 16),
                        const SizedBox(width: 4),
                        const Icon(Icons.battery_full,
                            color: Colors.white, size: 18),
                      ],
                    ),
                  ),
                ),
              ),


              // ── Dynamic Island ───────────────────────────────────
              Positioned(
                top: _bv + 12,
                left: _bh + _sw / 2 - 55,
                child: Container(
                  width: 110,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 12),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Color(0xFF0D1A0D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D150D),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0xFF1A2A1A), width: 1),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ),
              ),

              // ── Home indicator ───────────────────────────────────
              Positioned(
                bottom: _bv + 8,
                left: _bh + _sw / 2 - 65,
                child: Container(
                  width: 130,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              // ── Power button (right) ─────────────────────────────
              Positioned(
                right: -3,
                top: _bv + 110,
                child: Container(
                  width: 3,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3A3A3C),
                    borderRadius:
                        BorderRadius.horizontal(right: Radius.circular(2)),
                  ),
                ),
              ),

              // ── Mute switch (left) ───────────────────────────────
              Positioned(
                left: -3,
                top: _bv + 28,
                child: Container(
                  width: 3,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3A3A3C),
                    borderRadius:
                        BorderRadius.horizontal(left: Radius.circular(2)),
                  ),
                ),
              ),

              // ── Volume up (left) ─────────────────────────────────
              Positioned(
                left: -3,
                top: _bv + 88,
                child: Container(
                  width: 3,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3A3A3C),
                    borderRadius:
                        BorderRadius.horizontal(left: Radius.circular(2)),
                  ),
                ),
              ),

              // ── Volume down (left) ───────────────────────────────
              Positioned(
                left: -3,
                top: _bv + 158,
                child: Container(
                  width: 3,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3A3A3C),
                    borderRadius:
                        BorderRadius.horizontal(left: Radius.circular(2)),
                  ),
                ),
              ),

              // ── Inner screen edge glow ───────────────────────────
              Positioned(
                left: _bh,
                top: _bv,
                child: IgnorePointer(
                  child: Container(
                    width: _sw,
                    height: _sh,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_cr),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),

              // ── Drag-to-move: top bezel + status bar ────────────
              Positioned(
                left: 0,
                top: 0,
                child: DragToMoveArea(
                  child: SizedBox(
                    width: _sw + _bh * 2,
                    height: _bv + 52,
                  ),
                ),
              ),

              // ── Drag-to-move: bottom bezel + home indicator ──────
              Positioned(
                left: 0,
                top: _bv + _sh - 10,
                child: DragToMoveArea(
                  child: SizedBox(
                    width: _sw + _bh * 2,
                    height: _bv + 20,
                  ),
                ),
              ),

              // ── Close button (top-right corner of frame) ─────────
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => windowManager.close(),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close,
                        color: Colors.white, size: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
