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

### 5.1 Progetto Supabase remoto

Per lavorare sul backend condiviso, usa il progetto del team `kickly`, ospitato
nella regione Central EU. Non creare un secondo progetto per sostituirlo: il
database remoto del team è condiviso e va aggiornato tramite il flusso previsto
dal repository.

1. Accedi al progetto condiviso Supabase con il tuo account.
2. Recupera il project ref dalle impostazioni del progetto; inseriscilo nei
   comandi al posto di `<project-ref>`, senza aggiungere credenziali al
   repository.

### 5.2 Setup locale

L'ambiente Supabase locale richiede Docker; avvia Docker Desktop prima di
eseguire i comandi.

1. Verifica che Docker sia avviato:

   ```bash
   docker info
   ```

2. Dalla radice del repository avvia i servizi locali:

   ```bash
   supabase start
   ```

3. Ricrea il database locale applicando le migration e caricando i dati iniziali:

   ```bash
   supabase db reset
   ```

   Il reset applica i file in [`supabase/migrations/`](../../supabase/migrations/)
   e carica [`supabase/seed.sql`](../../supabase/seed.sql), perché
   [`supabase/config.toml`](../../supabase/config.toml) abilita il seed e
   specifica `./seed.sql`. Il comando è distruttivo per il database locale:
   non eseguirlo mai sul progetto remoto.

### 5.3 Collegamento e aggiornamento remoto

Per il progetto remoto usa una versione Supabase CLI 3.x o successiva. Dalla
versione 3.x `db push` senza `--remote` punta al database locale; perciò
specifica sempre esplicitamente l'opzione remota.

1. Autenticati:

   ```bash
   supabase login
   ```

2. Collega la cartella locale al progetto del team:

   ```bash
   supabase link --project-ref <project-ref>
   ```

3. Controlla le migration che verrebbero applicate, senza modificare il database:

   ```bash
   supabase db push --remote --dry-run
   ```

4. Dopo aver verificato l'anteprima, applica le migration:

   ```bash
   supabase db push --remote
   ```

   Questo comando non carica il seed. Prima di procedere con un aggiornamento
   remoto puoi consultare le opzioni disponibili:

   ```bash
   supabase db push --help
   ```

   In particolare, verifica le opzioni relative al seed e non usare
   `--include-seed` sul database remoto: il README del progetto raccomanda di
   mantenere i dati di test del seed solo nell'ambiente locale.

## 6. Edge Functions e secrets

### 6.1 Pubblicazione delle funzioni

Le cartelle funzione presenti in [`supabase/functions/`](../../supabase/functions/)
sono `pagamenti` e `rsvp`.

1. Pubblica la funzione RSVP:

   ```bash
   supabase functions deploy rsvp
   ```

2. Pubblica la funzione dei pagamenti con la verifica JWT del gateway disattivata:

   ```bash
   supabase functions deploy pagamenti --no-verify-jwt
   ```

   [`supabase/config.toml`](../../supabase/config.toml) configura già
   `verify_jwt = false` per `pagamenti`. Il gateway non deve richiedere un JWT
   Supabase alle chiamate webhook: Stripe autentica il webhook con la firma
   crittografica. Le azioni della funzione che richiedono un utente continuano
   comunque a verificare il token nel codice.

### 6.2 Secrets e variabili delle funzioni

Imposta i secrets esclusivamente da terminale, dopo aver collegato il progetto
remoto corretto. Sostituisci ogni segnaposto con il valore del tuo ambiente;
non incollare valori reali in file versionati, ticket o log.

```bash
supabase secrets set \
  'STRIPE_SECRET_KEY=<sk_test_...>' \
  'STRIPE_WEBHOOK_SECRET=<whsec_...>' \
  'STRIPE_SUCCESS_URL=<url-successo>' \
  'STRIPE_CANCEL_URL=<url-annullamento>' \
  'STRIPE_ACCOUNT_RETURN_URL=<url-ritorno-account>' \
  'STRIPE_ACCOUNT_REFRESH_URL=<url-aggiornamento-account>' \
  'RSVP_ALLOWED_ORIGIN=<origine-web-consentita>'
```

`STRIPE_SECRET_KEY` deve essere una chiave di test con prefisso `sk_test_`;
`STRIPE_WEBHOOK_SECRET` è il signing secret con prefisso `whsec_`. Le altre
variabili configurano gli URL di ritorno Stripe e l'origine ammessa dalla
funzione `rsvp`.

`SUPABASE_URL` e `SUPABASE_SERVICE_ROLE_KEY` sono forniti al runtime server
delle Edge Functions. La chiave `SUPABASE_SERVICE_ROLE_KEY` non va mai usata
nel client Flutter né inclusa nella configurazione dell'app.

La credenziale di Firebase per FCM non ha ancora un nome di variabile definito
nel codice del repository: l'integrazione push non è preconfigurata. Non
impostare un secret FCM inventando un nome; definirlo quando sarà implementato
il relativo supporto.

## 7. Stripe in modalità test e webhook

### 7.1 Account e chiavi di test

1. Usa Stripe esclusivamente in modalità test.
2. Per gli accrediti al Gestore del Campo, attiva Stripe Connect e completa la
   configurazione della piattaforma in modalità test.
3. Riconosci le chiavi solo dal prefisso: la chiave pubblicabile inizia con
   `pk_test_` e la chiave segreta con `sk_test_`. Non inserire mai una chiave
   segreta nel client o nel repository.

### 7.2 Endpoint e tipi di evento

L'endpoint della funzione attualmente presente nel repository è:

```text
https://<project-ref>.supabase.co/functions/v1/pagamenti
```

Nel codice attuale non è presente una rotta `/stripe-webhook`: il percorso
`.../stripe-webhook` citato nelle specifiche non corrisponde all'endpoint
implementato. Non configurarlo come endpoint operativo finché la funzione o il
routing non vengono aggiornati.

La funzione gestisce gli eventi Checkout `checkout.session.completed`,
`checkout.session.async_payment_succeeded`, `checkout.session.expired` e
`checkout.session.async_payment_failed`. Gli eventi
`payment_intent.succeeded`, `payment_intent.payment_failed`, `charge.refunded`
e `account.updated` non sono gestiti dal codice attuale; selezionarli da soli
nel pannello Stripe non completa il flusso Kickly.

1. Nel pannello Stripe in modalità test crea un endpoint webhook con l'URL
   operativo `https://<project-ref>.supabase.co/functions/v1/pagamenti`.
2. Seleziona gli eventi Checkout effettivamente supportati elencati sopra.
3. Copia il signing secret mostrato da Stripe nel secret
   `STRIPE_WEBHOOK_SECRET`, riconoscibile dal prefisso `whsec_`, seguendo la
   procedura della sezione 6. Non pubblicare né committare il valore.

### 7.3 Prova locale con Stripe CLI

1. Autentica Stripe CLI:

   ```bash
   stripe login
   ```

2. Avvia il listener e inoltra gli eventi alla funzione Supabase locale:

   ```bash
   stripe listen --forward-to http://127.0.0.1:54321/functions/v1/pagamenti
   ```

   Stripe CLI mostra un signing secret di test. Usalo solo come valore locale
   per `STRIPE_WEBHOOK_SECRET`, senza salvarlo nel repository.

3. Per verificare la ricezione di un tipo supportato, genera un evento Checkout:

   ```bash
   stripe trigger checkout.session.completed
   ```

   `stripe trigger payment_intent.succeeded`, indicato in alcune istruzioni,
   non verifica il webhook Kickly attuale perché quell'evento non è gestito.

4. Per simulare il pagamento riuscito di una Checkout Session usa la carta di
   test standard `4242 4242 4242 4242`, una data di scadenza futura e un CVC
   qualsiasi. Non usare dati di carte reali.

## 8. Firebase/FCM e limiti iOS

### 8.1 Configurazione Android

La configurazione Firebase non è ancora preimpostata nel repository.

1. Crea o seleziona un progetto nella console Firebase e attiva Firebase Cloud
   Messaging.
2. Registra un'app Android usando l'applicationId del progetto:
   `it.unisa.kickly.kickly`.
3. Scarica `google-services.json` e posizionalo in
   `android/app/google-services.json`.
4. Non committare mai `google-services.json`: può contenere identificativi e
   configurazione specifici del progetto Firebase. La configurazione Android
   e l'integrazione FCM dovranno essere completate prima che l'app possa usare
   le notifiche push.

### 8.2 Limiti iOS

Le notifiche push su dispositivi iOS richiedono un account Apple Developer a
pagamento. Per abilitarle occorre configurare le credenziali/certificati APNs
e abilitare la capability **Push Notifications** in Xcode. Xcode è disponibile
solo su macOS.

## 9. Avvio dell'app

### 9.1 Web

1. Dalla radice del repository verifica che Chrome sia riconosciuto da Flutter:

   ```bash
   flutter devices
   ```

2. Avvia l'app Web con la configurazione locale:

   ```bash
   flutter run -d chrome --dart-define-from-file=config.json
   ```

### 9.2 Android

1. Avvia un emulatore Android oppure collega un dispositivo fisico con il debug
   USB attivo.
2. Verifica che il dispositivo sia riconosciuto:

   ```bash
   flutter devices
   ```

3. Avvia l'app:

   ```bash
   flutter run --dart-define-from-file=config.json
   ```

### 9.3 iOS

L'esecuzione per iOS è disponibile esclusivamente su macOS con Xcode
installato. Avvia il simulatore iOS e poi l'app:

1. Apri il simulatore:

   ```bash
   open -a Simulator
   ```

2. Avvia l'app con la configurazione locale:

   ```bash
   flutter run --dart-define-from-file=config.json
   ```

## 10. Risoluzione dei problemi comuni

### 10.1 Configurazione Supabase mancante

Se `config.json` non esiste oppure il comando di avvio non include
`--dart-define-from-file=config.json`, l'app non riceve i valori necessari e
può mostrare un errore di configurazione mancante o di inizializzazione del
client Supabase.

1. Dalla radice del repository verifica che `config.json` esista e contenga
   `SUPABASE_URL` e `SUPABASE_ANON_KEY`.
2. Se manca, ricrealo copiando `config.example.json` come descritto nella
   sezione 4.
3. Riavvia l'app includendo `--dart-define-from-file=config.json`.

### 10.2 Docker o Supabase locale non avviato

Un daemon Docker fermo impedisce l'avvio dei servizi locali. Se Supabase non è
attivo, l'app può anche fallire la connessione all'API locale su
`127.0.0.1:54321`.

1. Avvia Docker Desktop e verifica che `docker info` termini senza errori.
2. Avvia Supabase dalla radice del repository:

   ```bash
   supabase start
   ```

3. Controlla lo stato dei servizi con `supabase status`, quindi riprova ad
   avviare l'app.

### 10.3 Migration remote fuori ordine o deploy fallito

Il deploy può fallire se una nuova migration in `supabase/migrations/` ha un
timestamp precedente a quello delle migration già presenti sul database remoto.

1. Verifica lo stato locale e remoto delle migration:

   ```bash
   supabase migration list --remote
   ```

2. Se una migration nuova ha un timestamp non successivo a quelle già applicate,
   non modificare migration già applicate e non correggere la cronologia con
   `supabase migration repair`. Crea invece una migration con timestamp attuale:

   ```bash
   supabase migration new <nome>
   ```

   Inserisci nella nuova migration la correzione necessaria. Se la PR contiene
   già il file fuori ordine, sostituisci quel file non ancora applicato con
   quello nuovo nella stessa PR.
3. Verifica l'anteprima e poi riprova il deploy:

   ```bash
   supabase db push --remote --dry-run
   supabase db push --remote
   ```

   Se lo stato remoto non è chiaro, fermati e chiedi al referente del database:
   non usare comandi di repair o reset sul database remoto.

### 10.4 Webhook Stripe rifiutato o Edge Function bloccata

Se il webhook riceve HTTP `401`, verifica che la funzione `pagamenti` sia
pubblicata senza verifica JWT del gateway e che la configurazione corrisponda
al webhook Stripe. Se la funzione non parte, l'errore può dipendere da secrets
mancanti o da un errore runtime Deno.

1. Per `pagamenti`, verifica che
   [`supabase/config.toml`](../../supabase/config.toml) contenga
   `verify_jwt = false` nella sezione `[functions.pagamenti]`; in alternativa,
   pubblicala con `--no-verify-jwt` come descritto nella sezione 6.
2. Controlla che il secret `STRIPE_WEBHOOK_SECRET` corrisponda al signing
   secret dell'endpoint Stripe e che le altre variabili richieste siano state
   configurate nel progetto remoto. Non inserire i loro valori nei log o nei
   ticket.
3. Se la funzione resta bloccata all'avvio, leggi i log dell'Edge Function e
   correggi gli errori di configurazione o runtime Deno. Per riprodurre
   localmente `pagamenti`, avviala con un file env conservato fuori dal
   repository:

   ```bash
   supabase functions serve pagamenti --env-file <percorso-file-env>
   ```

## 11. Esecuzione dei test

### 11.1 Test Flutter

1. Dalla radice del repository esegui i test Flutter:

   ```bash
   flutter test
   ```

2. Per generare anche la coverage locale, esegui:

   ```bash
   flutter test --coverage
   ```

   Il report viene scritto in `coverage/lcov.info`. Il README cita una soglia
   minima del 75%, ma il workflow CI attuale esegue `flutter test` e non misura
   la coverage.

### 11.2 Test Deno delle Edge Functions

1. Per eseguire i test di `pagamenti`:

   ```bash
   deno test --allow-env --allow-net supabase/functions/pagamenti
   ```

2. Per eseguire i test con la stessa forma usata dalla CI, ripeti il comando
   per ciascuna funzione:

   ```bash
   deno test --permit-no-files --allow-env --allow-net supabase/functions/<nome>
   ```

   Nel repository le funzioni sono `pagamenti` e `rsvp`.

### 11.3 Test database e RLS

1. Avvia Supabase in locale e applica migration e seed:

   ```bash
   supabase start
   supabase db reset
   ```

2. Esegui i test SQL:

   ```bash
   supabase test db
   ```

   In [`supabase/tests/`](../../supabase/tests/) sono presenti 11 file di test
   SQL: `adesione_lega_con_codice_test.sql`, `crea_lega_test.sql`,
   `letture_e_importi_test.sql`, `membri_lega_test.sql`,
   `realtime_partecipazione_test.sql`, `rls_ab_test.sql`,
   `rls_attiva_test.sql`, `rls_c_test.sql`, `rsvp_atomico_test.sql`,
   `schema_b_test.sql` e `schema_c_test.sql`.

3. I test RLS dedicati sono `rls_attiva_test.sql` (verifica che ogni tabella
   `public` abbia la RLS attiva), `rls_ab_test.sql` e `rls_c_test.sql` (verifica
   le policy di accesso e le operazioni consentite ai diversi utenti).

## 12. Pipeline CI/CD

### 12.1 Integrazione continua (CI)

La CI è definita in [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml).
Si avvia sulle pull request verso `develop` o `main` (apertura, aggiornamento,
riapertura o passaggio da Draft a pronta), sui push a `develop` o `main` e
manualmente tramite `workflow_dispatch`.

I job sono:

- `branch-name`: controlla il nome del branch nelle pull request.
- `agentic-checks`: verifica DG9 e produce avvisi su test o dipendenze
  modificati; aggiunge il riepilogo di tracciabilità dei test case.
- `analyze-and-test`: prepara Flutter e controlla formattazione, analisi
  statica e test.
- `build-web`: dopo i test, compila l'app Web in modalità release.
- `build-android`: sui push o avvii manuali prepara Java e Flutter e compila
  un APK debug.
- `changes`: rileva se il lavoro ha modificato `supabase/`.
- `supabase`: se ci sono modifiche Supabase, controlla le migration, avvia il
  database locale ed esegue i test database e Deno previsti.

### 12.2 Deploy Supabase e rilascio continuo (CD)

Il deploy del backend è gestito da
[`.github/workflows/db-deploy.yml`](../../.github/workflows/db-deploy.yml):

1. Su un push a `develop` che modifica migration o Edge Functions, collega il
   progetto e mostra l'anteprima delle migration.
2. Se l'anteprima riesce, applica le migration con
   `supabase db push --remote --yes` e pubblica le Edge Functions.
3. Un avvio manuale parte in modalità anteprima; l'applicazione effettiva
   richiede di selezionare l'opzione `applica`.

La CD è definita in [`.github/workflows/cd.yml`](../../.github/workflows/cd.yml)
e si avvia sui push a `main` o manualmente:

- `build-web` prepara Flutter, compila il sito e carica l'artifact per Pages.
- `deploy-web` pubblica l'app su GitHub Pages.
- `build-android` compila e carica l'APK Android come artifact.
- `release` crea una GitHub Release con l'APK allegato.

### 12.3 Come leggere una CI rossa

1. Nella pull request apri **Checks**, seleziona il workflow CI e poi il job e
   lo step falliti. Leggi il messaggio d'errore per individuare il controllo da
   riprodurre.
2. Se fallisce la formattazione, controlla in locale senza modificare i file:

   ```bash
   dart format --output=none --set-exit-if-changed .
   ```

   Se necessario, formatta e poi ripeti il controllo:

   ```bash
   dart format .
   ```

3. Per riprodurre l'analisi statica e i test Flutter:

   ```bash
   flutter analyze
   flutter test
   ```

4. Se la CI segnala errori di migration o test RLS, avvia Supabase locale,
   ricrea il database e ripeti i test:

   ```bash
   supabase start
   supabase db reset && supabase test db
   ```

5. Se fallisce il job Deno, esegui i test delle funzioni:

   ```bash
   deno test --permit-no-files --allow-env --allow-net supabase/functions/pagamenti
   deno test --permit-no-files --allow-env --allow-net supabase/functions/rsvp
   ```

6. Dopo aver corretto il problema, fai push sullo stesso branch: la CI riparte
   automaticamente. Per un errore di deploy remoto, consulta i log del workflow
   Deploy Supabase e non eseguire `supabase db reset` sul database remoto.
