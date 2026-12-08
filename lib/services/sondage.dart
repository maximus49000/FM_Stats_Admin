import 'dart:async';

/// Relance une tâche à intervalle fixe, sans jamais en chevaucher deux ; s'arrête sur [arreter].
class Sondage {
  final Duration periode;
  final Future<void> Function() tache;
  Timer? _t;
  bool _enCours = false;

  Sondage(this.periode, this.tache);

  bool get actif => _t != null;

  void demarrer() {
    _t ??= Timer.periodic(periode, (_) async {
      if (_enCours) return;
      _enCours = true;
      try {
        await tache();
      } catch (_) {
        // L'écran affiche déjà l'erreur de la lecture suivante.
      } finally {
        _enCours = false;
      }
    });
  }

  void arreter() {
    _t?.cancel();
    _t = null;
  }
}
