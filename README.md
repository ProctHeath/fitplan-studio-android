<div align="center">

<img src="docs/banniere.jpg" alt="FitPlan Studio pour Android : trois écrans de l'app, nutrition, résumé et progrès" width="100%">

<br>

![Android 7+](https://img.shields.io/badge/Android-7%2B-3DDC84?style=for-the-badge&logo=android&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Material 3](https://img.shields.io/badge/Material-3-757575?style=for-the-badge&logo=materialdesign&logoColor=white)
![Données locales](https://img.shields.io/badge/donn%C3%A9es-100%20%25%20locales-FF375F?style=for-the-badge)

**Un coach dans la poche : des programmes adaptés, des repas suivis au gramme près et des progrès qui se voient.**
<br>
Sans compte, sans pub, sans abonnement.

[Aperçu](#-aperçu) · [Fonctionnalités](#-fonctionnalités) · [Calculs](#-les-calculs) · [Télécharger](#-télécharger-lapp) · [Architecture](#-architecture)

</div>

---

## 📱 Aperçu

<div align="center">
<table>
<tr>
<td align="center" width="20%"><img src="docs/resume.png" width="100%" alt="Résumé du jour avec les anneaux"><br><sub><b>Résumé</b></sub></td>
<td align="center" width="20%"><img src="docs/programmes.png" width="100%" alt="Liste des programmes"><br><sub><b>Programmes</b></sub></td>
<td align="center" width="20%"><img src="docs/chrono.png" width="100%" alt="Séance en cours, repos lancé"><br><sub><b>Séance</b></sub></td>
<td align="center" width="20%"><img src="docs/nutrition.png" width="100%" alt="Repas de la journée"><br><sub><b>Nutrition</b></sub></td>
<td align="center" width="20%"><img src="docs/progres.png" width="100%" alt="Graphiques sur 30 jours"><br><sub><b>Progrès</b></sub></td>
</tr>
</table>
<sub>Captures réalisées avec un profil fictif.</sub>
</div>

## ✨ Fonctionnalités

| | |
|---|---|
| 🏋️ **Entraînement** | 5 programmes prêts à l'emploi et autant de séances perso que tu veux (Push, Pull, Jambes…), avec leur icône et leur couleur. L'app conseille le bon selon ton niveau, ton objectif et ton matériel. |
| ⏱️ **Séance guidée** | Un écran par série, en plein écran : le nom de l'exercice, un « 3, 2, 1 », puis le repos qui se lance tout seul. La série suivante part quand tu veux. |
| 💪 **Performances** | Répétitions et poids se règlent pendant la série. Chaque série est gardée et comparée à ce qui était prévu, et l'app te rappelle ta dernière fois. |
| 🥗 **Nutrition** | Recherche par nom, marque ou code-barres dans [Open Food Facts](https://fr.openfoodfacts.org), et 78 aliments courants disponibles hors ligne. |
| 📊 **Progrès** | Calories dépensées et mangées, durée, séries de jours, sur la semaine ou sur 30 jours. |
| 🎯 **Objectifs personnels** | Calories, protéines, glucides et lipides calculés à partir de ton profil. |
| 🔒 **Vie privée** | Aucun serveur, aucun compte. Seul le texte d'une recherche d'aliment est envoyé à Open Food Facts. Les données suivent la sauvegarde Google du téléphone, si elle est activée. |

## 🎨 Une icône qui s'adapte

Une icône adaptative, avec une version monochrome qui prend les couleurs du fond d'écran à partir d'Android 13.

<div align="center">
<table>
<tr>
<td align="center"><img src="docs/icone-ronde.png" width="96" alt="Icône ronde"><br><sub>Ronde</sub></td>
<td align="center"><img src="docs/icone-carree.png" width="96" alt="Icône carrée"><br><sub>Carrée</sub></td>
<td align="center"><img src="docs/icone-theme-clair.png" width="96" alt="Icône à thème clair"><br><sub>Thème clair</sub></td>
<td align="center"><img src="docs/icone-theme-sombre.png" width="96" alt="Icône à thème sombre"><br><sub>Thème sombre</sub></td>
</tr>
</table>
</div>

## 🧮 Les calculs

| Quoi | Comment |
|---|---|
| **Métabolisme de base** | Formule de Mifflin-St Jeor |
| **Maintien du poids** | Base × activité de la journée hors sport (1,4 / 1,6 / 1,8) + dépense moyenne des séances |
| **Perte de poids** | −20 %, 500 kcal au plus, avec un plancher de 1 500 kcal (homme) ou 1 200 kcal (femme) |
| **Prise de masse** | +10 %, 300 kcal au plus |
| **Protéines** | 1,8 g/kg en perte de poids ou prise de masse, sinon 1,4 g/kg |
| **Dépense d'une séance** | MET × 3,5 × poids ÷ 200 × minutes prévues × part des séries faites. Le temps passé entre les séries ne compte pas |

Les résultats sont **identiques à ceux de la version iPhone**, comparés sur 60 480 profils.

> [!IMPORTANT]
> L'app ne propose jamais de manger moins que ses besoins à une personne mineure ou déjà mince (IMC sous 18,5).
> Ces valeurs sont des estimations : elles ne remplacent pas l'avis d'un médecin ou d'un diététicien.

## 📥 Télécharger l'app

<div align="center">

[![Télécharger l'APK](https://img.shields.io/badge/T%C3%A9l%C3%A9charger-APK%202.3.0-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/TechXCorp/fitplan-studio-android/raw/main/apk/FitPlanStudio-2.3.0.apk)

</div>

1. Sur ton téléphone Android, touche le bouton ci-dessus.
2. Ouvre le fichier téléchargé.
3. Si Android le demande, autorise ton navigateur à **installer des applis inconnues**, puis reviens en arrière.
4. Touche **Installer**.

Il faut Android 7 ou plus récent et un processeur 64 bits (arm64), ce qui est le cas de presque tous les téléphones récents. Le fichier est aussi dans les [Releases](https://github.com/TechXCorp/fitplan-studio-android/releases) et dans le dossier [`apk`](apk).

> [!NOTE]
> L'app n'est pas sur le Play Store : Android peut afficher un avertissement, c'est normal pour un APK installé à la main.
> Empreinte SHA-256 du fichier, pour le vérifier : `f4294aed61e711075e50aea2628283dd16de6e32a741c0390370e9ae36c60c45`

## 🚀 Compiler le projet

**Il faut** Flutter 3.38 ou plus récent et le SDK Android, puis un émulateur ou un téléphone sous Android 7 ou plus récent.

```bash
git clone https://github.com/TechXCorp/fitplan-studio-android.git
cd fitplan-studio-android
flutter pub get
flutter run
```

**Créer les APK**, un par type de processeur :

```bash
flutter build apk --release --split-per-abi
```

Ils arrivent dans `build/app/outputs/flutter-apk/`. Pour un téléphone récent, prends `app-arm64-v8a-release.apk`.

> [!NOTE]
> La version 2 remplace l'app 1.x et reprend son profil, ses séances et ses repas, sans les données de démonstration que l'ancienne enregistrait.

> [!WARNING]
> Les APK sont signés avec la clé de débogage de la machine qui les compile. Il faut une vraie clé de signature pour publier sur le Play Store.

## 🏗 Architecture

```mermaid
flowchart LR
    UI["🖼️ lib/ui<br/>écrans Material 3"] <--> Store["🧠 Store<br/>ChangeNotifier"]
    Store --> Plan["🎯 NutritionPlan"]
    Store --> Stats["📊 FitnessStats"]
    Store <--> Files[("💾 Storage<br/>JSON local")]
    UI --> OFF["🌐 OpenFoodFacts"]
    Lib["📚 ProgramLibrary<br/>CommonFoods"] --> Store
```

- **Deux dossiers, deux rôles.** `lib/logic` contient les données et les formules, `lib/ui` les écrans.
- **Une seule source de données.** Les statistiques et les objectifs sont recalculés quand les données changent, jamais pendant l'affichage.
- **Aucune donnée perdue.** Chaque fichier est écrit à côté puis renommé, et un fichier abîmé est mis de côté au lieu d'être écrasé.
- **Des composants d'origine.** Barre de navigation, menus et boutons sont ceux d'Android.

### 🧪 Tests

```bash
flutter test
```

Ils couvrent les formules, les aliments, la recherche en ligne, les statistiques, la reprise des données de l'app 1.x et un parcours complet, de l'inscription à la réinitialisation.

Les conventions du projet sont décrites dans [`AGENTS.md`](AGENTS.md).

## 🍎 Et sur iPhone ?

La même app existe en SwiftUI, avec les composants d'Apple et l'analyse photo des repas en plus : [`fitplan-studio-ios`](https://github.com/TechXCorp/fitplan-studio-ios).

---

<div align="center">
<b>© 2026 TECHXCORP Dev Ind. All rights reserved.</b><br>
<sub>Installation autorisée pour un usage personnel uniquement, voir la <a href="LICENSE">licence</a>. Contact : <a href="mailto:contact@techxcorp.dev">contact@techxcorp.dev</a></sub><br>
<sub>Données alimentaires : <a href="https://fr.openfoodfacts.org">Open Food Facts</a>, sous licence <a href="https://opendatacommons.org/licenses/odbl/1-0/">ODbL</a>.</sub>
</div>
