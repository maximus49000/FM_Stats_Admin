import 'package:flutter/material.dart';

import '../models/etat_serveur.dart';
import '../services/admin_client.dart';
import '../services/heure_paris.dart';
import '../services/traductions.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';

class ServeurEcran extends StatelessWidget {
  final AdminClient client;
  const ServeurEcran({super.key, required this.client});

  @override
  Widget build(BuildContext context) => Charge<EtatServeur>(chargeur: client.serveur, contenu: (c, e) => _Contenu(e));
}

class _Contenu extends StatelessWidget {
  final EtatServeur e;
  const _Contenu(this.e);

  num? _n(Map<String, dynamic>? m, String k) => m?[k] is num ? m![k] as num : null;

  Widget _bandeau() {
    final enPanne = (e.taches ?? const <TacheServeur>[]).where((t) => t.etat == 'erreur').toList();
    if (e.taches == null) return const Bandeau(niveau: Niveau.attention, titre: 'État incomplet', detail: 'Le service n’a pas pu lire la liste de ses tâches.');
    if (enPanne.isEmpty) return const Bandeau(niveau: Niveau.ok, titre: 'Tout fonctionne', detail: 'Aucune tâche du service n’est en panne.');
    final noms = enPanne.map((t) => nomTache(t.nom).toLowerCase()).join(', ');
    final cause = enPanne.first.derniereErreur;
    return Bandeau(
      niveau: Niveau.probleme,
      titre: enPanne.length == 1 ? 'Une tâche est en panne' : '${enPanne.length} tâches sont en panne',
      detail: '$noms.${cause == null ? '' : '\n${erreurLisible(cause)}'}',
    );
  }

  Widget _tache(TacheServeur t) {
    final (libelle, niveau) = etatTache(t.etat);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(nomTache(t.nom), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))), Pastille(libelle, niveau)]),
        if (t.derniereExecution != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Dernier passage : ${formaterInstant(t.derniereExecution)}', style: const TextStyle(color: Colors.white60))),
        if (t.derniereErreur != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(erreurLisible(t.derniereErreur!), style: const TextStyle(color: rouge, height: 1.3))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = e.ressources;
    final mem = _n(r, 'memoire_mo'), memMax = _n(r, 'memoire_limite_mo'), cpu = _n(r, 'cpu_pourcent'), disque = _n(r, 'disque_libre_mo'), demarrage = _n(r, 'demarrage_s');
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      _bandeau(),
      const Titre('Ce que fait le serveur', aide: 'Les tâches qui tournent en continu.'),
      Carte(
        child: e.taches == null
            ? const Text('Information indisponible.')
            : e.taches!.isEmpty
                ? const Text('Aucune tâche.')
                : Column(children: [for (var i = 0; i < e.taches!.length; i++) ...[if (i > 0) const Divider(height: 1), _tache(e.taches![i])]]),
      ),
      const Titre('Santé de la machine'),
      Carte(
        child: r == null
            ? const Text('Information indisponible.')
            : Column(children: [
                if (mem != null && memMax != null && memMax > 0) Jauge(titre: 'Mémoire', texte: '${megaOctets(mem)} sur ${megaOctets(memMax)}', part: mem / memMax),
                if (cpu != null) Jauge(titre: 'Processeur', texte: '${cpu.round()} %', part: cpu / 100),
                if (disque != null) Padding(padding: const EdgeInsets.only(top: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Espace disque libre', style: TextStyle(fontWeight: FontWeight.w600)), Text(megaOctets(disque))])),
                if (demarrage != null) Padding(padding: const EdgeInsets.only(top: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Temps de démarrage', style: TextStyle(fontWeight: FontWeight.w600)), Text(duree(demarrage))])),
              ]),
      ),
      const Titre('Appels à API-Football', aide: 'Le quota de la journée.'),
      Carte(
        child: e.quotas == null
            ? const Text('Information indisponible.')
            : Column(children: [for (final p in e.quotas!.entries) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(joli(p.key)), Text('${p.value}', style: const TextStyle(fontWeight: FontWeight.w700))]))]),
      ),
      const Titre('Version en ligne'),
      Carte(
        child: e.version == null
            ? const Text('Information indisponible.')
            : Column(children: [
                for (final p in e.version!.entries)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(p.key == 'commit' ? 'Version' : p.key == 'demarree_le' ? 'Démarré le' : joli(p.key)), Text(p.key == 'demarree_le' ? formaterInstant(p.value) : '${p.value == 'inconnu' ? 'non renseignée' : p.value}')])),
                if (!e.retoursArriereDisponibles) const Padding(padding: EdgeInsets.only(top: 6), child: Text('L’historique des retours en arrière n’est pas disponible.', style: TextStyle(color: Colors.white60))),
              ]),
      ),
      const Titre('Incidents récents', aide: 'Ce que le service a remarqué d’anormal depuis son démarrage.'),
      Carte(
        child: e.incidents == null
            ? const Text('Information indisponible.')
            : e.incidents!.isEmpty
                ? const Row(children: [Icon(Icons.check_circle, color: vert), SizedBox(width: 10), Text('Aucun incident.')])
                : Column(children: [
                    for (final i in e.incidents!)
                      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Expanded(child: Text(incident(i.type), style: const TextStyle(fontWeight: FontWeight.w700))), Text(formaterInstant(i.instant), style: const TextStyle(color: Colors.white60))]),
                        if (i.detail.isNotEmpty) Text(erreurLisible(i.detail), style: const TextStyle(color: Colors.white70)),
                      ])),
                  ]),
      ),
    ]);
  }
}
