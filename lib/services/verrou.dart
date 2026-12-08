import 'package:local_auth/local_auth.dart';

/// Verrou de l'appareil (empreinte, visage ou code). Injectable pour les tests.
abstract class Verrou {
  Future<bool> disponible();
  Future<bool> authentifier();
}

class VerrouAppareil implements Verrou {
  final LocalAuthentication _a = LocalAuthentication();
  String? derniereErreur;

  @override
  Future<bool> disponible() async {
    try {
      return await _a.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authentifier() async {
    try {
      // stickyAuth : la fenêtre d'empreinte met l'appli en pause ; sans cela l'authentification
      // était annulée dès la lecture du doigt (boucle sur le lecteur).
      return await _a.authenticate(
        localizedReason: "Accès à l'administration FM_Stats",
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (e) {
      derniereErreur = e.toString();
      return false;
    }
  }
}

/// Décide s'il faut redemander l'authentification : à l'ouverture, ou après [delai] réel en arrière-plan.
///
/// La boîte système d'empreinte met elle-même l'appli en pause/reprise : tout changement d'état pendant
/// une authentification, ou dans la [grace] qui suit un succès, est ignoré. Le départ mémorisé est effacé
/// à chaque authentification, sinon un vieux départ reverrouillait aussitôt (boucle sur le lecteur).
class PorteVerrou {
  final Verrou verrou;
  final Duration delai;
  final Duration grace;
  DateTime? _quitteLe;
  DateTime? _graceJusqua;
  bool deverrouille = false;
  bool enCours = false;
  DateTime Function() maintenant;

  PorteVerrou(this.verrou, {this.delai = const Duration(seconds: 30), this.grace = const Duration(seconds: 5), DateTime Function()? maintenant})
      : maintenant = maintenant ?? DateTime.now;

  /// Appelé quand l'appli passe vraiment en arrière-plan (paused, jamais inactive).
  void miseEnArrierePlan() {
    if (enCours) return;
    final g = _graceJusqua;
    if (g != null && maintenant().isBefore(g)) return;
    _quitteLe ??= maintenant();
  }

  /// Vrai si l'application doit se verrouiller au retour au premier plan.
  bool doitSeVerrouiller() => !enCours && deverrouille && _quitteLe != null && maintenant().difference(_quitteLe!) >= delai;

  /// Retour au premier plan sans verrouillage : le prochain départ repart de zéro.
  void retourSansVerrou() => _quitteLe = null;

  /// [actif] : réglage de l'utilisateur. Appareil sans verrou : on ouvre (l'écran avertit).
  /// Une seule demande à la fois ; aucune relance automatique après un échec.
  Future<bool> ouvrir({required bool actif}) async {
    if (enCours) return deverrouille;
    _quitteLe = null;
    if (!actif) return deverrouille = true;
    enCours = true;
    try {
      if (!await verrou.disponible()) return deverrouille = true;
      deverrouille = false;
      final ok = await verrou.authentifier();
      if (ok) _graceJusqua = maintenant().add(grace);
      _quitteLe = null;
      return deverrouille = ok;
    } finally {
      enCours = false;
    }
  }
}
