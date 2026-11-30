# Appel vocal SOS — message en wolof et en français

> Pour : l'équipe produit, la personne qui enregistre la voix, l'équipe backend.

## À quoi ça sert

Un proche **qui n'a pas l'application** reçoit un SMS lors d'un SOS. Mais une partie de nos utilisateurs et de leurs proches **ne lit pas**. L'appel automatique double le SMS : le téléphone du proche **sonne**, une voix explique la situation, et il suffit d'appuyer sur **1** pour être mis en relation avec la personne en danger.

## Déroulement d'un appel

1. Awa déclenche un SOS (ou son trajet escalade en SOS).
2. Ses proches **sans l'application** reçoivent le SMS avec le lien de suivi **et** un appel.
3. Le proche décroche et entend :
   - le **message wolof enregistré** (fichier audio) ;
   - le **message français** (voix de synthèse, avec le prénom d'Awa), répété deux fois.
4. Il appuie sur **1** : l'appel est transféré vers le téléphone d'Awa. Sinon : « Merci. Consultez le SMS pour suivre sa position. »

**Jamais d'appel pour une alerte discrète** (code de détresse) : le proche ne doit pas rappeler une personne peut-être sous la contrainte.

## Contrainte importante : le message wolof est le même pour tout le monde

Le backend joue **un seul fichier audio wolof**, identique pour tous les appels. Il **ne peut donc pas contenir le prénom** de la personne en danger : c'est la partie française (voix de synthèse) qui le dit. Le texte wolof doit rester **général**.

## Le texte à enregistrer

### Wolof — ⚠️ brouillon, à faire valider par un locuteur natif

> *Salaamaalekum. JammTech la. Benn ci say mbokk dafa soxla ndimbal léegi. Dinañu la yónne ab SMS ngir nga xam fi mu nekk. Bu la neexee woo ko, bësal benn.*

Sens visé (pour vérifier la traduction) :

> « Bonjour. Ici JammTech. Un de vos proches a besoin d'aide maintenant. Nous vous envoyons un SMS pour savoir où il se trouve. Pour l'appeler, appuyez sur 1. »

Ce brouillon **ne doit pas être enregistré tel quel**. Il faut le faire relire et adapter par un locuteur wolof natif (formulation naturelle, ton rassurant, mots compris en ville comme au village). Points à vérifier en particulier : « soxla ndimbal » (a besoin d'aide), la tournure pour « appuyez sur 1 » et la formule de politesse d'ouverture.

### Français (déjà intégré, voix de synthèse)

> « Ici JammTech. *[Prénom]* a besoin d'aide. Vous allez recevoir sa position par SMS. Appuyez sur 1 pour l'appeler. »

Option recommandée : enregistrer aussi une **version française par une vraie voix**, plus rassurante qu'une voix de synthèse. Elle serait alors générale, comme le wolof (« Un de vos proches… »), et le prénom ne serait plus dit oralement, seulement dans le SMS. Décision produit à prendre.

## Guide d'enregistrement

**Qui** : un locuteur natif, voix calme, posée et claire. Pas de musique, pas d'effet.

**Où** : une pièce calme, porte fermée, loin de la rue, de la télé et du ventilateur. Un placard rempli de vêtements fait un très bon studio. Un smartphone récent suffit, posé à 20 cm de la bouche.

**Comment** :
- Parler **lentement**, en articulant : le message passe par une ligne téléphonique, qui dégrade le son.
- Durée visée : **8 à 12 secondes**.
- Faire **5 prises** et garder la meilleure.
- Laisser une demi-seconde de silence au début et à la fin.

**Fichier à livrer** :

| Paramètre | Valeur |
|---|---|
| Format | MP3 |
| Canaux | mono |
| Fréquence | 22 050 Hz (ou 16 000 Hz) |
| Débit | 64 kb/s |
| Volume | normalisé, sans saturation |
| Nom | `sos_wo.mp3` |

## Mise en service (équipe backend)

1. Héberger `sos_wo.mp3` à une **adresse publique stable**, par exemple un bucket Supabase Storage public dédié (`voice-prompts`).
2. Renseigner les secrets : `VOICE_PROVIDER=twilio`, `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `VOICE_FROM` (numéro Twilio capable d'appeler le Sénégal), `VOICE_CALLBACK_URL`, `VOICE_AUDIO_WO_URL`.
3. **Tester sur de vrais numéros Orange, Free et Expresso** : qualité du son, réception de la touche 1, numéro affiché chez le proche.
4. Suivre les appels dans `sos_notifications` (`channel = 'voice'`).

## Coût et décisions à prendre

- **Devis** : coût par minute vers les mobiles sénégalais, auprès de Twilio et d'un opérateur local (Orange). Le coût dépend du volume ; le backend limite déjà les appels aux SOS non silencieux, pour les proches sans l'application.
- **Numéro affiché** : un numéro local inspire confiance (« ce n'est pas une arnaque »), alors qu'un numéro étranger risque de ne pas être décroché. À privilégier.
- **Langue du proche** : aujourd'hui, wolof puis français pour tous. Plus tard : laisser l'utilisateur choisir la langue de chaque proche (wolof, français, pulaar, sérère…). Demande à faire au backend.
