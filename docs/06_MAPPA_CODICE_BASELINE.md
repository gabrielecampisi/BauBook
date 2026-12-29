# Mappa preliminare codice (snapshot fornito)

Questa mappa è ricavata dallo ZIP `BauBook-feature-baubook-redesign.zip` disponibile in questa conversazione; l'agente deve verificare che il checkout corrente coincida.

| File | Evidenza / ruolo |
|---|---|
| `lib/screens/dog_list_screen.dart` | `DogListScreen`, `_Header`, `_Stat`, `_Tile`, `DogAvatar`, `_DogCard`; usa `AssistantButton(size: 56)` come `floatingActionButton`; avvia `WizardScreen` quando non ci sono animali e wizard non completato. |
| `lib/screens/wizard_screen.dart` | `WizardScreen`, `_WizardScreenState`, `_step` a 3 passi (proprietario, veterinario, primo animale), `completeWizard()`, navigazione con `Navigator`. |
| `lib/screens/dog_form_screen.dart` | `DogFormScreen`, `_PhotoPicker`, `BarcodeScanPage`: riutilizzare per il primo animale. |
| `lib/main.dart` | Costruzione `theme: buildTheme(false)`; individuare implementazione tema prima di introdurre componenti. |
| `lib/screens/assistant_screen.dart` | Schermata Agent: non modificare logica in queste tre fasi. |
| `pubspec.yaml` | Inventario dipendenze e asset da verificare; non aggiungere pacchetti senza approvazione. |

Non è un audit esaustivo del repository: verificare gli altri file e le dipendenze durante il passo 00.
