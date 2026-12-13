import 'dart:async';

import 'package:flutter/material.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Meldet einmal [onGesehen], sobald das Kind mindestens 1 Sekunde lang zu
/// mindestens 50 % sichtbar war (Zählregel für Ausspielungen).
class KeschSichtbar extends StatefulWidget {
  final Key erkennungsKey;
  final VoidCallback onGesehen;
  final Widget child;

  const KeschSichtbar({
    super.key,
    required this.erkennungsKey,
    required this.onGesehen,
    required this.child,
  });

  @override
  State<KeschSichtbar> createState() => _KeschSichtbarState();
}

class _KeschSichtbarState extends State<KeschSichtbar> {
  Timer? _uhr;
  bool _gemeldet = false;

  void _sichtbarkeit(VisibilityInfo info) {
    if (_gemeldet) return;
    if (info.visibleFraction >= 0.5) {
      _uhr ??= Timer(const Duration(seconds: 1), () {
        if (!mounted || _gemeldet) return;
        _gemeldet = true;
        widget.onGesehen();
      });
    } else {
      _uhr?.cancel();
      _uhr = null;
    }
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VisibilityDetector(
      key: widget.erkennungsKey,
      onVisibilityChanged: _sichtbarkeit,
      child: widget.child,
    );
  }
}
