/// Fonctionnalités activées par version.
///
/// V1 (publication) : **Transport sécurisé** uniquement.
/// V2 : ajouter `--dart-define=FEATURE_HOME=true` pour réactiver la maison
/// sécurisée (caméras, alarme, alertes, enregistrements). Tout le code reste
/// en place, il est seulement masqué.
abstract final class Features {
  static const home = bool.fromEnvironment('FEATURE_HOME');
}
