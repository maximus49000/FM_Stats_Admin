import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/suivi.dart';
import '../services/admin_client.dart';
import '../services/heure_paris.dart';
import '../services/sondage.dart';
import '../services/traductions.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';
import 'liste_noire_ecran.dart';

class SuiviEcran extends StatefulWidget {
  final AdminClient client;
  final Duration periodeFlux;
  const SuiviEcran({super.key, required this.client, this.periodeFlux = const Duration(seconds: 3)});

  @override
  State<SuiviEcran> createState() => _SuiviEtat();
}

class _SuiviEtat extends State<SuiviEcran> with WidgetsBindingObserver {
  String _vue = 'direct';
  String _periode = '24h';
  Map<String, dynamic>? _donnees;
  Object? _erreur;
  bool _charge = false;
  late final Sondage _flux = Sondage(widget.periodeFlux, _lire);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lire();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flux.arreter();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) {
      if (_vue == 'flux') _flux.demarrer();
    } else {
      _flux.arreter();
    }
  }

  Future<void> _lire() async {
    if (_charge) return;
    _charge = true;
    final vue = _vue;
    try {
      final d = await widget.client.suivi(vue, vue == 'flux' ? {'limite': '60'} : (vue == 'direct' ? {} : {'periode': _periode}));
      if (mounted && vue == _vue) {
        setState(() {
          _donnees = d;
          _erreur = null;
        });
      }
    } catch (e) {
      if (mounted && vue == _vue) setState(() => _erreur = e);
    } finally {
      _charge = false;
    }
  }

  void _choisir(String v) {
    setState(() {
      _vue = v;
      _donnees = null;
      _erreur = null;
    });
    if (v == 'flux') {
      _flux.demarrer();
    } else {
      _flux.arreter();
    }
    _lire();
  }

  @override
  Widget build(BuildContext context) {
    final horsPeriode = _vue == 'flux' || _vue == 'direct';
    return Column(children: [
      SizedBox(
        height: 54,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          for (final v in vuesSuivi)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), child: ChoiceChip(label: Text(v.$2), selected: _vue == v.$1, onSelected: (_) => _choisir(v.$1))),
        ]),
      ),
      if (!horsPeriode)
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final p in periodesSuivi)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: ChoiceChip(
                  label: Text(p.$2),
                  selected: _periode == p.$1,
                  onSelected: (_) {
                    setState(() {
                      _periode = p.$1;
                      _donnees = null;
                    });
                    _lire();
                  },
                ),
              ),
          ]),
        ),
      Expanded(
        child: _erreur != null
            ? BlocErreur(erreur: _erreur!, surReessayer: _lire)
            : _donnees == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(onRefresh: _lire, child: _Rendu(vue: _vue, donnees: _donnees!, client: widget.client)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.shield_outlined),
          label: const Text('Liste noire (clients bloqués)'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListeNoireEcran(client: widget.client))),
        ),
      ),
    ]);
  }
}

/// Erreur d'une action dite à l'écran.
String texteErreur(Object e) => e is ErreurAdmin ? '$e' : 'Quelque chose s’est mal passé.';

num _n(Object? v) => v is num ? v : 0;
List<Map<String, dynamic>> _liste(Object? v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : <Map<String, dynamic>>[];

class _Rendu extends StatelessWidget {
  final String vue;
  final Map<String, dynamic> donnees;
  final AdminClient client;
  const _Rendu({required this.vue, required this.donnees, required this.client});

  Widget _page(List<Widget> enfants) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: enfants);

  @override
  Widget build(BuildContext context) {
    switch (vue) {
      case 'direct':
        final par = (donnees['par_minute'] as List?)?.map((e) => _n(e)).toList() ?? <num>[];
        final max = par.isEmpty ? 0 : par.reduce((a, b) => a > b ? a : b);
        return _page([
          const Titre('Sur les 5 dernières minutes', aide: 'L’activité du service à l’instant.'),
          Carte(child: Wrap(spacing: 28, runSpacing: 16, children: [
            Chiffre('${_n(donnees['visiteurs'])}', 'visiteurs', couleur: vert),
            Chiffre('${(_n(donnees['requetes_par_s']) * 60).round()}', 'requêtes par minute'),
            Chiffre('${_n(donnees['erreurs'])}', 'erreurs', couleur: _n(donnees['erreurs']) > 0 ? rouge : null),
            Chiffre('${_n(donnees['p95_ms']).round()} ms', 'temps de réponse (95 % des pages)'),
          ])),
          if (par.isNotEmpty) ...[
            const Titre('Requêtes minute par minute', aide: 'La barre de droite est la minute en cours.'),
            Carte(child: SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final v in par) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Container(height: max == 0 ? 4 : 8 + 74 * (v / max), decoration: BoxDecoration(color: vert, borderRadius: BorderRadius.circular(6))))),
            ]))),
          ],
        ]);
      case 'visiteurs':
        return _page([
          const Titre('Visiteurs sur la période'),
          Carte(child: Wrap(spacing: 28, runSpacing: 16, children: [
            Chiffre('${_n(donnees['uniques'])}', 'visiteurs différents', couleur: vert),
            Chiffre('${_n(donnees['nouveaux'])}', 'nouveaux'),
            Chiffre('${_n(donnees['recurrents'])}', 'déjà venus'),
          ])),
        ]);
      case 'pages':
        final l = _liste(donnees['pages']);
        return _page([const Titre('Pages les plus consultées'), Carte(child: Classement([for (final p in l.take(15)) ('${p['chemin']}', _n(p['requetes']))], unite: 'vues'))]);
      case 'performance':
        final l = _liste(donnees['plus_lentes']);
        return _page([
          const Titre('Pages les plus lentes', aide: 'Temps de réponse pour 95 % des visites.'),
          Carte(child: Column(children: [
            if (l.isEmpty) const Text('Rien à signaler.'),
            for (final p in l.take(15)) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Expanded(child: Text('${p['chemin']}', overflow: TextOverflow.ellipsis)), Text('${_n(p['p95_ms']).round()} ms', style: TextStyle(fontWeight: FontWeight.w800, color: _n(p['p95_ms']) > 2000 ? rouge : (_n(p['p95_ms']) > 800 ? orange : vert)))])),
          ])),
        ]);
      case 'erreurs':
        final l = _liste(donnees['par_route']);
        final total = _n(donnees['total']), err = _n(donnees['erreurs']);
        return _page([
          const Titre('Erreurs'),
          Carte(child: Wrap(spacing: 28, runSpacing: 16, children: [Chiffre('$err', 'requêtes en erreur', couleur: err > 0 ? rouge : vert), Chiffre('$total', 'requêtes au total')])),
          const Titre('Où elles se produisent'),
          Carte(child: l.isEmpty ? const Text('Aucune erreur.') : Column(children: [for (final p in l.take(15)) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Pastille('${p['statut']}', Niveau.probleme), const SizedBox(width: 10), Expanded(child: Text('${p['chemin']}', overflow: TextOverflow.ellipsis)), Text('${p['requetes']}×', style: const TextStyle(fontWeight: FontWeight.w700))]))])),
        ]);
      case 'origine':
        final pays = _liste(donnees['pays']);
        final villes = _liste(donnees['villes']);
        return _page([
          const Titre('D’où viennent les visiteurs'),
          Carte(child: Classement([for (final p in pays.take(12)) ('${p['nom']}', _n(p['visiteurs']))], unite: 'visiteurs')),
          const Titre('Villes'),
          Carte(child: Classement([for (final v in villes.take(10)) ('${v['nom']}${('${v['pays']}').isEmpty ? '' : ' (${v['pays']})'}', _n(v['visiteurs']))], unite: 'visiteurs')),
        ]);
      case 'clients':
        return _page([
          const Titre('Qui consulte le service'),
          Carte(child: Classement([for (final p in _liste(donnees['familles'])) (familleClient('${p['nom']}'), _n(p['requetes']))], unite: 'requêtes')),
          const Titre('Navigateurs'),
          Carte(child: Classement([for (final p in _liste(donnees['navigateurs']).take(8)) ('${p['nom']}', _n(p['requetes']))], unite: 'requêtes')),
          const Titre('Téléphones et ordinateurs'),
          Carte(child: Classement([for (final p in _liste(donnees['appareils']).take(8)) ('${p['nom']}', _n(p['requetes']))], unite: 'requêtes')),
        ]);
      case 'suspects':
        return _Suspects(client: client, suspects: _liste(donnees['suspects']));
      case 'flux':
        final l = _liste(donnees['lignes']);
        return _page([
          const Titre('Dernières requêtes', aide: 'Se met à jour toutes les 3 secondes.'),
          Carte(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Column(children: [
            if (l.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Aucune requête pour l’instant.')),
            for (final r in l)
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 48, child: Text(formaterInstant(r['t']).split(' ').last, style: const TextStyle(color: Colors.white60, fontSize: 13))),
                Pastille('${r['statut']}', _n(r['statut']) >= 500 ? Niveau.probleme : (_n(r['statut']) >= 400 ? Niveau.attention : Niveau.ok)),
                const SizedBox(width: 8),
                Expanded(child: Text('${r['url']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
              ])),
          ])),
        ]);
    }
    return _page([const Vide(Icons.help_outline, 'Vue inconnue.')]);
  }
}

/// Visiteurs à l'usage inhabituel : rien n'est bloqué sans votre accord.
class _Suspects extends StatefulWidget {
  final AdminClient client;
  final List<Map<String, dynamic>> suspects;
  const _Suspects({required this.client, required this.suspects});

  @override
  State<_Suspects> createState() => _SuspectsEtat();
}

class _SuspectsEtat extends State<_Suspects> {
  late final List<Map<String, dynamic>> _liste = [...widget.suspects];

  Future<void> _bloquer(Map<String, dynamic> s) async {
    final raisons = ((s['raisons'] as List?) ?? const []).map((e) => '$e').toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bloquer ce visiteur ?'),
        content: Text('${raisons.join('\n')}\n\nIl recevra un refus sur tout le service. Vous pourrez le débloquer depuis la liste noire.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(110, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Bloquer'))],
      ),
    );
    if (ok != true) return;
    try {
      final raison = 'suspect validé : ${raisons.isEmpty ? '' : raisons.first}';
      await widget.client.bloquer('visiteur', '${s['visiteur']}', raison.length > 80 ? raison.substring(0, 80) : raison);
      if (mounted) setState(() => _liste.remove(s));
    } catch (e) {
      if (mounted) messageBas(context, texteErreur(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_liste.isEmpty) return ListView(children: const [Vide(Icons.verified_user, 'Aucun suspect sur la période : tout est normal.')]);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
      const Titre('Visiteurs à vérifier', aide: 'Leur usage semble anormal. Rien n’est bloqué sans votre accord.'),
      for (final s in _liste)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Carte(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('Visiteur ${s['visiteur']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))), Pastille(familleClient('${s['famille'] ?? ''}'), Niveau.attention)]),
              if ('${s['agent'] ?? ''}'.isNotEmpty) Text('${s['agent']}', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 6),
              Text('${s['requetes']} requêtes · ${s['urls']} pages différentes · ${s['erreurs']} erreurs', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              for (final r in ((s['raisons'] as List?) ?? const [])) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.chevron_right, size: 18, color: orange), Expanded(child: Text('$r'))]),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => _bloquer(s), child: const Text('Bloquer ce visiteur')),
            ]),
          ),
        ),
    ]);
  }
}
