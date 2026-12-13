import 'package:flutter/material.dart';

/// Lässt einmal einen schrägen Lichtstreifen über das Kind laufen, sobald
/// [aktiv] von false auf true springt. Zieht den Blick an, ohne zu blinken oder zu
/// stören. Schaltet das System Animationen ab, passiert nichts.
class KeschGlanz extends StatefulWidget {
  final bool aktiv;
  final Widget child;

  const KeschGlanz({super.key, required this.aktiv, required this.child});

  @override
  State<KeschGlanz> createState() => _KeschGlanzState();
}

class _KeschGlanzState extends State<KeschGlanz>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ablauf = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didUpdateWidget(KeschGlanz alt) {
    super.didUpdateWidget(alt);
    if (widget.aktiv && !alt.aktiv) _starten();
  }

  void _starten() {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _ablauf.forward(from: 0);
  }

  @override
  void dispose() {
    _ablauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ablauf,
      child: widget.child,
      builder: (context, kind) {
        if (!_ablauf.isAnimating) return kind!;
        // Streifen wandert von links außerhalb nach rechts außerhalb.
        final t = Curves.easeInOut.transform(_ablauf.value) * 1.6 - 0.3;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (flaeche) => LinearGradient(
            begin: const Alignment(-1, -0.4),
            end: const Alignment(1, 0.4),
            colors: [
              Colors.white.withAlpha(0),
              Colors.white.withAlpha(150),
              Colors.white.withAlpha(0),
            ],
            stops: [
              (t - 0.18).clamp(0.0, 1.0).toDouble(),
              t.clamp(0.0, 1.0).toDouble(),
              (t + 0.18).clamp(0.0, 1.0).toDouble(),
            ],
          ).createShader(flaeche),
          child: kind,
        );
      },
    );
  }
}

/// Lässt das Kind zweimal sanft „atmen“ (auf 105 % und zurück), kurz nachdem
/// [aktiv] von false auf true springt – für den Knopf, nach dem Glanz.
class KeschPuls extends StatefulWidget {
  final bool aktiv;
  final Widget child;

  const KeschPuls({super.key, required this.aktiv, required this.child});

  @override
  State<KeschPuls> createState() => _KeschPulsState();
}

class _KeschPulsState extends State<KeschPuls>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ablauf = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  late final Animation<double> _groesse = _ablauf.drive(
    TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.05).chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.05, end: 1.0).chain(CurveTween(curve: Curves.easeIn)),
        weight: 1,
      ),
    ]),
  );

  @override
  void didUpdateWidget(KeschPuls alt) {
    super.didUpdateWidget(alt);
    if (widget.aktiv && !alt.aktiv) _starten();
  }

  Future<void> _starten() async {
    if (MediaQuery.disableAnimationsOf(context)) return;
    // Erst wenn der Glanz über das Bild gelaufen ist.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    for (var i = 0; i < 2; i++) {
      if (!mounted) return;
      await _ablauf.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ablauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _groesse, child: widget.child);
}
