import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/estimation.dart';
import '../models/ligue.dart';
import '../models/synchro.dart';
import '../services/admin_client.dart';
import '../services/sondage.dart';
import '../services/traductions.dart';
import '../widgets/ui.dart';

/// Charger des saisons d'une ligue : choix, coût estimé, confirmation, avancement, annulation.
class SynchroEcran extends StatefulWidget {
  final AdminClient client;
  final Ligue ligue;
  final Duration periodeSondage;
  const SynchroEcran({super.key, required this.client, required this.ligue, this.periodeSondage = const Duration(seconds: 3)});

  @override
  State<SynchroEcran> createState() => _SynchroEtat();
}

class _SynchroEtat extends State<SynchroEcran> with WidgetsBindingObserver {
  bool _toutes = true;
  final Set<int> _choisies = {};
  Estimation? _estimation;
  String? _erreur;
  bool _confirme = false;
  bool _lancement = false;
  Synchro? _synchro;
  int _jeton = 0; // ignore les estimations périmées
  late final Sondage _sondage = Sondage(widget.periodeSondage, _lire);
  final TextEditingController _plafond = TextEditingController();
  final ScrollController _defil = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reprendre();
    _estimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sondage.arreter();
    _plafond.dispose();
    _defil.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) {
      if (_synchro?.estActive == true) _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  /// Une synchro déjà en cours sur cette ligue (lancée avant, ou 409) : on la suit.
  Future<void> _reprendre() async {
    try {
      final toutes = await widget.client.synchros();
      final active = toutes.where((s) => s.ligue == widget.ligue.ligue && s.estActive).toList();
      if (active.isNotEmpty && mounted) _suivre(active.first);
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  void _suivre(Synchro s) {
    setState(() => _synchro = s);
    if (s.estActive) {
      _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  Future<void> _lire() async {
    final s = _synchro;
    if (s == null) return;
    final n = await widget.client.synchro(s.id);
    if (mounted) _suivre(n);
  }

  Object get _saisons => _toutes ? 'toutes' : (_choisies.toList()..sort());

  Future<void> _estimer() async {
    final mon = ++_jeton;
    if (!_toutes && _choisies.isEmpty) {
      setState(() => _estimation = null);
      return;
    }
    try {
      final e = await widget.client.estimer(widget.ligue.ligue, _saisons);
      if (mounted && mon == _jeton) {
        setState(() {
          _estimation = e;
          _erreur = null;
        });
      }
    } on ErreurAdmin catch (e) {
      if (mounted && mon == _jeton) {
        setState(() {
          _estimation = null;
          _erreur = '$e';
        });
      }
    }
  }

  Future<void> _lancer() async {
    if (_lancement) return;
    setState(() {
      _lancement = true;
      _erreur = null;
    });
    try {
      final s = await widget.client.lancerSynchro(widget.ligue.ligue, _saisons, confirmer: true);
      if (mounted) {
        setState(() => _confirme = false);
        _suivre(s);
        _montrerAvancement('Chargement lancé : suivi de l’avancement en haut de l’écran.');
      }
    } on ErreurAdmin catch (e) {
      if (e.genre == GenreErreur.conflit) {
        // Une synchro tourne déjà sur cette ligue : ce n'est pas une erreur, on affiche son avancement.
        await _reprendre();
        if (mounted) _montrerAvancement('Un chargement est déjà en cours pour cette ligue : voici son avancement.');
      } else if (mounted) {
        setState(() => _erreur = '$e');
        _montrerAvancement('Lancement refusé : $e');
      }
    } finally {
      if (mounted) setState(() => _lancement = false);
    }
  }

  /// Le bouton est en bas de page, l'avancement en haut : on remonte et on confirme par un message.
  void _montrerAvancement(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    if (_defil.hasClients) _defil.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Future<void> _annuler() async {
    final s = _synchro;
    if (s == null) return;
    try {
      await widget.client.annuler(s.id);
      await _lire();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  Future<void> _regler() async {
    final n = int.tryParse(_plafond.text.trim());
    if (n == null || n < 1 || n > 100000) {
      setState(() => _erreur = 'Le plafond doit être un nombre entre 1 et 100 000.');
      return;
    }
    try {
      await widget.client.reglerPlafond(n);
      await _estimer();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  Widget _avancement(Synchro s) {
    final niveau = s.etat == 'terminee' ? Niveau.ok : (s.etat == 'erreur' ? Niveau.probleme : (s.estActive ? Niveau.ok : Niveau.neutre));
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Expanded(child: Text('Chargement en cours', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), Pastille(etatSynchro(s.etat).split(' (').first, niveau)]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: s.total > 0 ? s.fait / s.total : null, minHeight: 12, color: vert, backgroundColor: Colors.white12)),
        const SizedBox(height: 8),
        Text('${s.fait} étapes terminées sur ${s.total} · ${s.appels} appels utilisés'),
        if (s.attente != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('En pause : ${s.attente}', style: const TextStyle(color: orange))),
        if (s.erreur != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(erreurLisible(s.erreur!), style: const TextStyle(color: rouge))),
        if (etatSynchro(s.etat).contains('(')) Padding(padding: const EdgeInsets.only(top: 6), child: Text(etatSynchro(s.etat))),
        if (s.estActive) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton(onPressed: _annuler, child: const Text('Annuler le chargement'))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.ligue;
    final e = _estimation;
    final active = _synchro?.estActive == true;
    final peutLancer = e != null && !e.depasse && _confirme && !_lancement && !active;
    return Scaffold(
      appBar: AppBar(title: Text(l.nom)),
      body: ListView(controller: _defil, padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        if (_synchro != null) ...[_avancement(_synchro!), const SizedBox(height: 8)],
        const Titre('1. Quelles saisons charger ?', aide: 'Charger des saisons récupère les matchs, les joueurs et les blessures auprès d’API-Football.'),
        Carte(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Toutes les saisons', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${l.saisonsConnues.length} saisons connues pour cette ligue'),
              value: _toutes,
              onChanged: active
                  ? null
                  : (v) {
                      setState(() => _toutes = v);
                      _estimer();
                    },
            ),
            if (!_toutes)
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final s in (l.saisonsConnues.toList()..sort((a, b) => b.compareTo(a))))
                  FilterChip(
                    label: Text('$s'),
                    selected: _choisies.contains(s),
                    onSelected: active
                        ? null
                        : (v) {
                            setState(() => v ? _choisies.add(s) : _choisies.remove(s));
                            _estimer();
                          },
                  ),
              ]),
          ]),
        ),
        const Titre('2. Ce que ça va coûter'),
        Carte(
          child: e == null
              ? Text(_toutes || _choisies.isNotEmpty ? 'Calcul en cours…' : 'Choisissez au moins une saison.')
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('de ${e.appelsMin} à ${e.appelsMax} appels', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Limite que vous avez fixée : ${e.plafond} appels.', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  if (!e.depasse) const Row(children: [Icon(Icons.check_circle, color: vert, size: 20), SizedBox(width: 8), Expanded(child: Text('Dans la limite autorisée.'))]),
                  if (e.depasse) ...[
                    const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.block, color: rouge, size: 20), SizedBox(width: 8), Expanded(child: Text('Au-dessus de la limite : le service refusera ce chargement. Choisissez moins de saisons ou relevez la limite.', style: TextStyle(color: rouge)))]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: TextField(controller: _plafond, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nouvelle limite (1 à 100 000)'))),
                      const SizedBox(width: 8),
                      FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(90, 52)), onPressed: _regler, child: const Text('Régler')),
                    ]),
                  ],
                  const SizedBox(height: 6),
                  const Text('Estimation indicative : le nombre réel peut varier.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ]),
        ),
        if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 12), child: Bandeau(niveau: Niveau.probleme, titre: 'Impossible de continuer', detail: _erreur)),
        const Titre('3. Lancer'),
        Carte(
          child: Column(children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _confirme,
              onChanged: e == null || e.depasse || active ? null : (v) => setState(() => _confirme = v == true),
              title: const Text('Je confirme : ce chargement utilisera des appels API-Football.'),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: peutLancer ? _lancer : null, child: Text(_lancement ? 'Lancement…' : (active ? 'Chargement en cours' : 'Lancer le chargement'))),
          ]),
        ),
      ]),
    );
  }
}
