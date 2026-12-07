# Manuale di installazione di Kickly

| | |
|---|---|
| **Progetto** | Kickly |
| **Riferimento** | KCK-95 |
| **Versione** | 0.1 |
| **Data** | 07/12/2026 |
| **Autori** | Pietro Senatore |
| **Revisori** | Mario Celzo, Renato Mancino |
| **Stato** | Bozza |

## Revision History

| Data | Versione | Descrizione | Autori |
|---|---|---|---|
| 07/12/2026 | 0.1 | Prima stesura | Pietro Senatore |

## Indice

1. [Introduzione](#1-introduzione)
   1.1 [Scopo del documento](#11-scopo-del-documento)
   1.2 [Definizioni, acronimi e abbreviazioni](#12-definizioni-acronimi-e-abbreviazioni)
   1.3 [Riferimenti](#13-riferimenti)
2. [Requisiti software e account](#2-requisiti-software-e-account)
3. [Clonazione del repository](#3-clonazione-del-repository)
4. [Configurazione di `config.json`](#4-configurazione-di-configjson)
5. [Setup Supabase locale e remoto](#5-setup-supabase-locale-e-remoto)
6. [Edge Functions e secrets](#6-edge-functions-e-secrets)
7. [Stripe in modalità test e webhook](#7-stripe-in-modalita-test-e-webhook)
8. [Firebase/FCM e limiti iOS](#8-firebasefcm-e-limiti-ios)
9. [Avvio dell'app](#9-avvio-dellapp)
10. [Risoluzione dei problemi comuni](#10-risoluzione-dei-problemi-comuni)
11. [Esecuzione dei test](#11-esecuzione-dei-test)
12. [Pipeline CI/CD](#12-pipeline-cicd)

## 1. Introduzione

### 1.1 Scopo del documento

Questo manuale guida nell'installazione e nella configurazione dell'ambiente
necessario per lavorare su Kickly e avviare l'applicazione. Le istruzioni
distinguono i requisiti comuni da quelli necessari solo per sviluppare o
eseguire servizi locali e per compilare l'app per iOS.

### 1.2 Definizioni, acronimi e abbreviazioni

| Termine | Definizione |
|---|---|
| **Secret** | Valore riservato usato per autenticare un servizio o autorizzare un'operazione. Non va inserito nel repository, nei log o in comunicazioni pubbliche. |
| **Migration** | File SQL versionato che descrive una modifica al database e viene applicato in ordine. |
| **Edge Function** | Funzione server eseguita nell'ambiente Supabase, usata per gestire operazioni lato backend. |
| **Webhook** | Richiesta HTTP inviata da un servizio a un endpoint per notificare un evento; l'origine va verificata, per esempio tramite firma. |
| **RLS** | *Row Level Security*: regole PostgreSQL che limitano quali righe un ruolo può leggere o modificare. |
| **BaaS** | *Backend as a Service*: servizio gestito che fornisce componenti backend, come database e autenticazione. |

### 1.3 Riferimenti

- [Requisiti di Kickly (RAD)](../rad/requisiti.md)
- [Class diagram dell'SDD](../modelli/class_diagram_sdd.md)
- [Design goal dell'SDD](../sdd/design_goals.md)
- [Documentazione ufficiale Flutter](https://docs.flutter.dev/)
- [Documentazione ufficiale Supabase](https://supabase.com/docs)
- [Documentazione ufficiale Stripe](https://docs.stripe.com/)
- [Documentazione ufficiale Firebase](https://firebase.google.com/docs)

## 2. Requisiti software e account

### Software

- **Flutter 3.47.0** e Dart, la versione Flutter usata dal progetto.
- **Supabase CLI 3.2.0**, in linea con la versione fissata nei workflow del
  repository.
- **Stripe CLI**, per le attività di sviluppo e verifica dell'integrazione
  Stripe.
- **Deno 2**, per eseguire e testare le Edge Functions.
- **Git**, per clonare e aggiornare il repository.
- **Visual Studio Code** con le estensioni **Flutter** e **Dart**.
- Un browser, come Chrome, per provare la versione Web; per Android, un
  dispositivo o emulatore Android.
- **Docker Desktop** è necessario solo per avviare e usare l'ambiente Supabase
  locale.
- **Xcode** è richiesto solo per compilare o avviare l'app per iOS; è
  disponibile esclusivamente su macOS.

### Account

- Un account **GitHub** con accesso al repository `UnisaKickly/kickly`.
- Un account **Supabase** e l'accesso al progetto necessario per le attività
  che usano il backend.
- Un account **Stripe** configurato in modalità test.
- Un account **Firebase** per le attività relative a Firebase e FCM.

## 3. Clonazione del repository

1. Aprire un terminale e clonare il repository:

   ```bash
   git clone https://github.com/UnisaKickly/kickly.git
   ```

2. Entrare nella cartella creata:

   ```bash
   cd kickly
   ```

3. Passare al branch `develop`:

   ```bash
   git switch develop
   ```

   In alternativa, si può usare `git checkout develop`.

4. Installare le dipendenze Flutter:

   ```bash
   flutter pub get
   ```

## 4. Configurazione di `config.json`

Il file `config.json` contiene la configurazione locale dell'applicazione. È
ignorato dal [`.gitignore`](../../.gitignore): non va mai aggiunto o committato
nel repository. Il modello da cui partire è [`config.example.json`](../../config.example.json).

1. Dalla radice del repository, copiare il file di esempio:

   ```bash
   cp config.example.json config.json
   ```

   In PowerShell si può usare anche:

   ```powershell
   Copy-Item config.example.json config.json
   ```

2. Aprire `config.json` e impostare le chiavi attive:

   | Chiave | Significato |
   |---|---|
   | `SUPABASE_URL` | URL del progetto Supabase, nel formato `https://<id-progetto>.supabase.co`. |
   | `SUPABASE_ANON_KEY` | Chiave pubblica/anon del progetto Supabase. Non inserire la chiave `service_role`: aggira le policy RLS e non deve essere usata nell'app. |

   `STRIPE_PUBLISHABLE_KEY` è il nome previsto per una chiave pubblicabile
   Stripe in modalità test lato client; il relativo formato inizia con
   `pk_test_`. È opzionale e predisposta per un'eventuale configurazione del
   client Stripe: non è richiesta dal modello attuale
   [`config.example.json`](../../config.example.json).

3. Avviare l'app passando il file di configurazione:

   ```bash
   flutter run --dart-define-from-file=config.json
   ```

   Per avviare esplicitamente la versione Web in Chrome:

   ```bash
   flutter run -d chrome --dart-define-from-file=config.json
   ```

## 5. Setup Supabase locale e remoto

TODO

## 6. Edge Functions e secrets

TODO

## 7. Stripe in modalità test e webhook

TODO

## 8. Firebase/FCM e limiti iOS

TODO

## 9. Avvio dell'app

TODO

## 10. Risoluzione dei problemi comuni

TODO

## 11. Esecuzione dei test

TODO

## 12. Pipeline CI/CD

TODO
