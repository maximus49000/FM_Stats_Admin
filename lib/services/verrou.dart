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

/// Décide s'il faut redemander l'authentification : à l'ouverture, ou après [delai] en arrière-plan.
class PorteVerrou {
  final Verrou verrou;
  final Duration delai;
  DateTime? _quitteLe;
  bool deverrouille = false;
  DateTime Function() maintenant;

  PorteVerrou(this.verrou, {this.delai = const Duration(seconds: 60), DateTime Function()? maintenant}) : maintenant = maintenant ?? DateTime.now;

  void miseEnArrierePlan() => _quitteLe = maintenant();

  /// Vrai si l'application doit se verrouiller au retour au premier plan.
  bool doitSeVerrouiller() => deverrouille && _quitteLe != null && maintenant().difference(_quitteLe!) >= delai;

  /// [actif] : réglage de l'utilisateur. Appareil sans verrou : on ouvre (l'écran avertit).
  Future<bool> ouvrir({required bool actif}) async {
    if (!actif) return deverrouille = true;
    if (!await verrou.disponible()) return deverrouille = true;
    return deverrouille = await verrou.authentifier();
  }
}
