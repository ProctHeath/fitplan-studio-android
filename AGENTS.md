## Goal
- FitPlan Studio pour Android (Flutter) : même design, mêmes fonctions et mêmes calculs que la version iOS (`../fitplan_studio_ios`), avec les composants Material 3 d'origine à la place du Liquid Glass

## Constraints & Preferences
- Interface en français, tutoiement, thème sombre. Palette partagée avec iOS dans `lib/ui/theme.dart`
- Identifiant `com.fitplan.studio`, à ne pas changer : il permet de mettre à jour l'app 1.x sans perte de données
- L'ancien projet (`~/fitplan_studio_2`) n'est plus utilisé

## Architecture
- `lib/logic` : modèles, formules, données, sans aucun écran. `Store` est la seule source de données ; ses valeurs dérivées sont recalculées quand les données changent
- `lib/ui` : un fichier par écran, composants communs dans `components.dart`
- `StoreTab` : un onglet caché ou recouvert ne se redessine pas. Une longue liste de lignes doit être un `Sliver` ou un `ListView.builder`
- `Storage` : un fichier JSON par type de données. Les longues listes passent par `writeList`, qui les convertit hors du fil de l'interface
- `ProgramStyle` : icônes et couleurs des séances perso. Leurs noms sont enregistrés et communs avec iOS : ne pas les renommer
- Séance : `Store` gère le déroulé (`WorkoutPhase`), `WorkoutPlayerScreen` l'affiche, `_FitPlanAppState` réveille `catchUp` à la fin des décomptes. Seul le repos démarre seul
- `SetLog` : répétitions et poids d'une série faite, au même format que sur iOS. `Store.entry` propose la suivante, `WorkoutSession.exercises` garde le détail
- `Store._importLegacy` : reprend une seule fois les données de l'app 1.x, sans ses séances et repas de démonstration

## Règles
- Toute modification d'une formule, d'un aliment ou d'un programme doit être faite aussi côté iOS. Les règles de calcul sont décrites dans l'`AGENTS.md` de la version iOS
- Un champ ajouté à un modèle sauvegardé doit être facultatif à la lecture
- Icône : tracés identiques à iOS dans `res/drawable/ic_launcher_*.xml` (fond, premier plan, monochrome)

## Commandes
- Tests : `flutter test` (calculs, reprise des données, parcours complet de l'app)
- APK : `flutter build apk --release --split-per-abi`
- Release : mettre l'APK arm64 dans `apk/FitPlanStudio-X.Y.Z.apk`, puis envoyer l'étiquette annotée `vX.Y.Z`. Son message devient le texte de la release (`.github/workflows/release.yml`)
- Les variantes debug et profile s'installent à côté de la vraie app (suffixe `.debug`)

## Known Issues
- La version release est signée avec la clé de débogage de ce Mac, comme l'app 1.x. Une vraie clé est nécessaire pour le Play Store
