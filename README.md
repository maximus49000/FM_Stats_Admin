# FM_Stats admin

Application Android (Flutter) d'administration du service FM_Stats : suivi des consultations, ligues (activer, désactiver, synchroniser avec estimation et plafond), état du serveur.

- L'adresse du service et le jeton administrateur se saisissent **sur le téléphone** (Réglages) et restent dans le stockage sécurisé. Aucun identifiant réel n'est dans ce dépôt ni dans l'APK.
- Tests : `outils/tests_serveur.ps1` (au serveur, jamais au poste) ; `-Analyser` pour l'analyse statique.
- APK : `outils/construire.ps1`.
- Conception et plan : dépôt FM_Stats, `docs/superpowers/specs/2026-12-08-apk-administration-design.md` et `docs/superpowers/plans/2026-12-08-apk-administration-application.md`.
