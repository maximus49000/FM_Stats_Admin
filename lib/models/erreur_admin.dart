/// Cause d'un échec d'appel à l'administration, dite en français à l'écran.
enum GenreErreur { nonAutorise, desactive, indexEnPreparation, conflit, requeteInvalide, reseau, serveur }

class ErreurAdmin implements Exception {
  final GenreErreur genre;
  final String message;
  const ErreurAdmin(this.genre, this.message);

  /// Jamais le jeton : seul le message (déjà expurgé) est rendu.
  @override
  String toString() => message;
}
