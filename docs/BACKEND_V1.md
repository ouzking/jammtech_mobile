# JammTech — Cap V1 : Transport sécurisé

> Note à l'équipe backend · 1ᵉʳ décembre 2026

## Décision

La **première version publiée** sur le Play Store et l'App Store est **« JammTech — Transport sécurisé »**. Elle répond au besoin le plus urgent au Sénégal : la sécurité dans les taxis, clandos, motos et transports en commun.

La **maison sécurisée** (caméras, alarme, désarmement, alertes d'intrusion, enregistrements) arrive en **V2**. Côté mobile, elle n'est pas supprimée : elle est masquée et se réactive à la compilation (`--dart-define=FEATURE_HOME=true`). **Côté backend, ne rien supprimer** : tables, fonctions et tests de la maison restent en place.

## Ce que la V1 utilise

| Domaine | Appels backend utilisés |
|---|---|
| Connexion | `signInWithOtp(shouldCreateUser: true)` → `verifyOTP(sms)` — **plus de mot de passe** (voir ci-dessous) |
| Profil | `get_dashboard` (profil, compteurs), `profiles.full_name`, avatar |
| Code secret | `set_security_codes`, `get_security_codes_status` |
| Proches | `trusted_contacts`, `get_people_i_protect`, `leave_trusted_contact` |
| Trajet | `trip-start`, `trip-checkin`, `trip-arrive`, `trip-cancel`, `trip_extend`, `set_trip_vehicle`, `get_transport_summary`, `get_trip_live`, `get_trips_i_watch`, canal `trip:<id>` |
| SOS | `sos-trigger`, `sos-resolve`, `push_location`, `get_live_location`, canaux `inbox:<id>` et `location:<id>` |
| Push | `register_push_token`, types `sos`, `sos_silent`, `sos_closed`, `silent_tracking`, `trip_*` |
| Conformité | `export_my_data`, `delete-account` |

**Non utilisés en V1** (à garder pour la V2) : `set_arm_mode`, `disarm`, `devices`, `device-event`, `security_alerts`, `recordings`, `vehicles`, `tracker-event`.

## Trois changements à connaître

1. **Connexion par SMS, sans mot de passe.** L'application vise aussi les personnes qui lisent difficilement, comme Wave : numéro → code SMS → prénom → code secret à 4 chiffres. Testé sur le backend local, ça fonctionne sans modification. Conséquence : **un SMS par inscription et par connexion sur un nouveau téléphone**.
2. **Un seul « code secret ».** Le code de désarmement (`set_security_codes`) sert de code secret : il déverrouille l'application et répond à « Tout va bien ? » (`trip-checkin`). Le code de contrainte s'appelle « code de détresse » dans l'interface.
3. **Cartes et recherche d'adresses : OpenStreetMap.** L'application appelle directement les tuiles OSM et Nominatim (gratuits, mais limités à un usage modéré). Plus de clé Google Maps.

## Ce qu'il faut pour publier la V1

**Indispensable**
- [ ] **Mise en production** : secrets GitHub (`SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_PASSWORD`, `PROJECT_REF`, `SEND_SMS_HOOK_SECRETS`), puis envoi de l'URL et de la clé publishable à l'équipe mobile.
- [ ] **Fournisseur SMS réel** pour les codes de connexion, les SOS et les trajets.
- [ ] **Projet Firebase (FCM)**, sans lequel aucune notification push n'arrive : `google-services.json`, `GoogleService-Info.plist`, clé APNs.
- [ ] **Délai du hook SMS** : en local, la première demande de code a échoué (« Failed to reach hook within 5 s », démarrage à froid de `auth-send-sms`). À surveiller en production : préchauffage ou délai plus long.

**Fortement recommandé**
- [ ] **Proxy de géocodage** (Edge Function avec cache) ou fournisseur payant (MapTiler, Stadia) : la politique de Nominatim interdit l'usage intensif depuis une application.
- [ ] **Appel vocal automatique** pour les SOS (voir ci-dessous).

## Proposition : appel vocal pour les proches qui ne lisent pas

Aujourd'hui, un proche sans l'application reçoit un **SMS**. Or une partie de notre public ne lit pas. Nous proposons d'ajouter, pour les **SOS uniquement**, un **appel automatique** avec un message enregistré, idéalement en **wolof** et en français :

> « Ici JammTech. Awa a besoin d'aide. Vous allez recevoir sa position par SMS. Appuyez sur 1 pour la rappeler. »

Possible avec Twilio Voice ou l'API d'Orange, dans `_shared/notify.ts`, en complément du SMS. À chiffrer.

## Questions ouvertes

- Faut-il envoyer le SMS « trajet démarré » à tous les proches, ou seulement à ceux qui n'ont pas l'application (coût) ?
- Les textes des SMS sont-ils déjà validés avec un locuteur wolof pour une version bilingue ?

Questions ou remarques : une issue sur `jammtech_backend`, ou directement sur ce document.
