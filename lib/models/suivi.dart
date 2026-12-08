class EntreeListeNoire {
  final String type;
  final String valeur;
  final String raison;
  final String depuis;
  const EntreeListeNoire({required this.type, required this.valeur, required this.raison, required this.depuis});

  factory EntreeListeNoire.fromJson(Map<String, dynamic> j) => EntreeListeNoire(
        type: '${j['type'] ?? ''}',
        valeur: '${j['valeur'] ?? ''}',
        raison: '${j['raison'] ?? ''}',
        depuis: '${j['depuis'] ?? ''}',
      );
}

/// Vues de `/api/admin/suivi/{vue}` : (nom côté service, libellé affiché).
const vuesSuivi = [
  ('direct', 'En ce moment'),
  ('visiteurs', 'Visiteurs'),
  ('pages', 'Pages vues'),
  ('performance', 'Lenteurs'),
  ('erreurs', 'Erreurs'),
  ('origine', 'Pays'),
  ('clients', 'Appareils'),
  ('suspects', 'Suspects'),
  ('flux', 'Flux en direct'),
];
const periodesSuivi = [('1h', '1 h'), ('24h', '24 h'), ('7j', '7 jours'), ('30j', '30 jours'), ('tout', 'Tout')];
