import 'package:flutter/material.dart';

import 'screens/ligues_ecran.dart';
import 'screens/reglages_ecran.dart';
import 'screens/serveur_ecran.dart';
import 'screens/suivi_ecran.dart';
import 'services/connexion.dart';
import 'widgets/ui.dart';
import 'services/verrou.dart';

ThemeData themeSombre() => themeAdmin();

/// Coque à quatre onglets. Sans jeton enregistré, l'application s'ouvre sur Réglages.
class CoqueAdmin extends StatefulWidget {
  final Session session;
  const CoqueAdmin({super.key, required this.session});

  @override
  State<CoqueAdmin> createState() => _CoqueEtat();
}

class _CoqueEtat extends State<CoqueAdmin> {
  static const _reglages = 3;
  late int _onglet = widget.session.connectee ? 0 : _reglages;

  Widget _corps() {
    final c = widget.session.client;
    if (_onglet == _reglages) return ReglagesEcran(session: widget.session, surConnecte: () => setState(() => _onglet = 0));
    if (c == null) return const Center(child: Text('Connectez-vous d’abord dans Réglages.'));
    // La clé liée au client recrée l'écran quand le jeton change.
    return KeyedSubtree(
      key: ValueKey('$_onglet-${identityHashCode(c)}'),
      child: switch (_onglet) {
        0 => SuiviEcran(client: c),
        1 => LiguesEcran(client: c),
        _ => ServeurEcran(client: c),
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(const ['Suivi du service', 'Ligues', 'Serveur', 'Réglages'][_onglet])),
        body: _corps(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _onglet,
          onDestinationSelected: (i) => setState(() => _onglet = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.insights), label: 'Suivi'),
            NavigationDestination(icon: Icon(Icons.sports_soccer), label: 'Ligues'),
            NavigationDestination(icon: Icon(Icons.dns), label: 'Serveur'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Réglages'),
          ],
        ),
      );
}

/// Verrou d'appareil à l'ouverture, puis la coque.
class PorteAdmin extends StatefulWidget {
  final Session session;
  final PorteVerrou porte;
  const PorteAdmin({super.key, required this.session, required this.porte});

  @override
  State<PorteAdmin> createState() => _PorteEtat();
}

class _PorteEtat extends State<PorteAdmin> with WidgetsBindingObserver {
  bool? _ouvert;
  bool _chargee = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _demarrer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _demarrer() async {
    await widget.session.charger();
    _chargee = true;
    await _verrouiller();
  }

  bool _enCours = false;

  Future<void> _verrouiller() async {
    if (_enCours) return;
    _enCours = true;
    try {
      final ok = await widget.porte.ouvrir(actif: await widget.session.verrouActif() && widget.session.connectee);
      if (mounted) setState(() => _ouvert = ok);
    } finally {
      _enCours = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.paused && !_enCours) widget.porte.miseEnArrierePlan();
    if (_enCours || widget.porte.enCours) return; // la fenêtre d'empreinte provoque pause/reprise : ne pas relancer
    if (etat == AppLifecycleState.resumed) {
      if (widget.porte.doitSeVerrouiller()) {
        setState(() => _ouvert = null);
        _verrouiller();
      } else {
        widget.porte.retourSansVerrou();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ouvert == true && _chargee) return CoqueAdmin(session: widget.session);
    if (_ouvert == false) {
      return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lock, size: 48),
        const SizedBox(height: 12),
        const Text('Application verrouillée'),
        const SizedBox(height: 12),
        FilledButton(onPressed: _verrouiller, child: const Text('Déverrouiller')),
      ])));
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
