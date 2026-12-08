import 'package:flutter/material.dart';

int _entier(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;

/// « #RRGGBB » vers une couleur ; gris si le texte est illisible.
Color couleurDepuisHex(String? hex) {
  final t = (hex ?? '').replaceAll('#', '').trim();
  final v = t.length == 6 ? int.tryParse(t, radix: 16) : null;
  return v == null ? const Color(0xFF888888) : Color(0xFF000000 | v);
}

String hexDepuisCouleur(Color c) {
  String d(double x) => (x * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${d(c.r)}${d(c.g)}${d(c.b)}'.toUpperCase();
}

/// Un item du catalogue global : sa couleur est la même dans tous les championnats.
class ItemCatalogue {
  final String id;
  final String libelle;
  final String couleur;
  const ItemCatalogue({required this.id, required this.libelle, required this.couleur});

  Color get teinte => couleurDepuisHex(couleur);

  factory ItemCatalogue.fromJson(Map<String, dynamic> j) => ItemCatalogue(id: '${j['id']}', libelle: '${j['libelle'] ?? j['id']}', couleur: '${j['couleur'] ?? ''}');
}

/// Une plage de positions d'une saison reliée à un item.
class CategorieSaison {
  final String id;
  final String libelle;
  final int p1;
  final int p2;
  final String couleur;
  final bool misEnAvant;
  const CategorieSaison({required this.id, required this.libelle, required this.p1, required this.p2, this.couleur = '', this.misEnAvant = false});

  Color get teinte => couleurDepuisHex(couleur);

  factory CategorieSaison.fromJson(Map<String, dynamic> j) => CategorieSaison(
        id: '${j['id']}',
        libelle: '${j['label'] ?? j['id']}',
        p1: _entier(j['p1']),
        p2: _entier(j['p2']),
        couleur: '${j['couleur'] ?? ''}',
        misEnAvant: j['mis_en_avant'] == true,
      );

  Map<String, dynamic> versJson() => {'id': id, 'p1': p1, 'p2': p2, 'mis_en_avant': misEnAvant};
}

/// L'état d'une saison : validée (l'IA ne la repasse pas), à vérifier (doute), importée ou saisie à la main.
class EtatSaison {
  final String etat;
  final String? source;
  final int? clubs;
  const EtatSaison({required this.etat, this.source, this.clubs});

  static EtatSaison? depuis(Object? j) => j is Map ? EtatSaison(etat: '${j['etat']}', source: j['source'] as String?, clubs: j['clubs'] is int ? j['clubs'] as int : null) : null;

  bool get validee => etat == 'validee' || etat == 'manuelle';
}

class ResumeSaison {
  final int saison;
  final EtatSaison etat;
  final int nbCategories;
  const ResumeSaison({required this.saison, required this.etat, required this.nbCategories});

  factory ResumeSaison.fromJson(Map<String, dynamic> j) =>
      ResumeSaison(saison: _entier(j['saison']), etat: EtatSaison(etat: '${j['etat']}', source: j['source'] as String?, clubs: j['clubs'] is int ? j['clubs'] as int : null), nbCategories: _entier(j['nb_categories']));
}

class PositionsSaison {
  final List<CategorieSaison> categories;
  final EtatSaison? etat;
  const PositionsSaison({required this.categories, this.etat});

  factory PositionsSaison.fromJson(Map<String, dynamic> j) => PositionsSaison(
        categories: ((j['categories'] as List?) ?? const []).whereType<Map>().map((e) => CategorieSaison.fromJson(e.cast<String, dynamic>())).toList(),
        etat: EtatSaison.depuis(j['etat']),
      );
}

/// Libellés français des états d'une saison (null = jamais définie).
({String texte, int niveau}) libelleEtat(String? etat) => switch (etat) {
      'validee' => (texte: 'Validée', niveau: 0),
      'manuelle' => (texte: 'Saisie à la main', niveau: 0),
      'doute' => (texte: 'À vérifier', niveau: 1),
      'importee' => (texte: 'Importée, à valider', niveau: 2),
      _ => (texte: 'Non définie', niveau: 3),
    };

/// Vérifie les plages avant l'envoi : un message en français, ou null si tout va bien.
String? verifierPlages(List<CategorieSaison> cats, int? clubs) {
  if (cats.isEmpty) return 'Ajoutez au moins une catégorie.';
  final prises = <int, String>{};
  for (final c in cats) {
    if (c.p1 < 1 || c.p2 < c.p1) return '${c.libelle} : les positions ${c.p1} à ${c.p2} sont invalides.';
    if (clubs != null && c.p2 > clubs) return '${c.libelle} : la position ${c.p2} dépasse les $clubs clubs.';
    for (var p = c.p1; p <= c.p2; p++) {
      final autre = prises[p];
      if (autre != null) return 'La position $p est dans deux catégories ($autre et ${c.libelle}).';
      prises[p] = c.libelle;
    }
  }
  return null;
}
