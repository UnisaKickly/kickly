# Test end-to-end con Patrol (KCK-309)

Questo documento spiega come eseguire in locale i test di sistema di Kickly
scritti con [Patrol](https://patrol.leancode.co/documentation) e riporta
l'esito dello spike KCK-309.

## Cos'e' e perche'

Il Test Plan (`C12_TP.md`, §6.1 Testing di Sistema) sceglie Patrol come
strumento per il testing di sistema: un framework open source per Flutter che
avvia l'app reale su un dispositivo (qui l'emulatore Android), riproduce le
azioni di un utente (tap, inserimento di testo) e controlla cio' che compare
sullo schermo. A differenza dei test in `test/`, che usano i mock del livello
Data, un test Patrol attraversa tutti i livelli: GUI, Control, Repository e il
backend Supabase vero.

I test Patrol seguono le stesse regole di `docs/test/README.md`: solo test case
della TCS, un test per TC, esito atteso dall'oracolo della TCS.

## Requisiti

| Strumento | Versione usata nello spike |
|---|---|
| Flutter | 3.47.0 |
| `patrol` (dev_dependency) | 4.12.0 |
| `patrol_cli` | 4.10.0 |
| Android SDK + emulatore | AVD `Medium_Phone_API_37.0` (Android API 37) |
| Backend | progetto Supabase online del team (vedi sotto) |

In alternativa al progetto online si puo' usare Supabase in locale, che richiede
Docker e la Supabase CLI (vedi "Backend locale").

## Preparazione (una tantum)

1. Installa la CLI di Patrol e mettila nel `PATH`:

   ```bash
   flutter pub global activate patrol_cli
   export PATH="$HOME/.pub-cache/bin:$PATH"
   ```

   Se `patrol doctor` segnala `ANDROID_HOME` non impostata, aggiungi anche
   `export ANDROID_HOME="$HOME/Library/Android/sdk"` (macOS).

2. Controlla l'ambiente: `patrol doctor` (le voci Android devono essere verdi).

3. Configurazione del backend: si usa il `config.json` gia' presente nella
   radice del repo (ignorato da git, vedi `config.example.json`), con
   `SUPABASE_URL` e `SUPABASE_ANON_KEY` del progetto online. Le chiavi non vanno
   mai scritte in documenti, ticket o commit.

4. Account di test: alcuni TC richiedono un account gia' esistente. Per
   `TC_1.3_4` serve un Giocatore con email e password della pre-condizione del
   TC in `C12_TCS.md` (dati fittizi della TCS) e onboarding completato. Va creato **una sola
   volta** sul progetto online, con le stesse chiamate che fa l'app
   (`SupabaseAccountRepository`), usando solo la chiave anon e il token
   dell'utente (mai la service_role):

   - registrazione: `POST <SUPABASE_URL>/auth/v1/signup` con header `apikey`
     e corpo `{"email", "password", "data": {"nome": "Marco", "cognome":
     "Rossi", "eta": 26}}` (il trigger crea la riga di `account`). Prima
     controllare con `GET <SUPABASE_URL>/auth/v1/settings` che
     `mailer_autoconfirm` sia `true`: altrimenti la signup manderebbe una mail
     di conferma a un indirizzo reale;
   - login: `POST <SUPABASE_URL>/auth/v1/token?grant_type=password` e uso del
     JWT restituito come `Authorization: Bearer` nelle chiamate seguenti;
   - ruolo: `PATCH /rest/v1/account?id=eq.<id>` con
     `{"ruolo_account": "Giocatore"}`;
   - Player Card: `POST /rest/v1/giocatore` con `{"account_id": "<id>",
     "ruolo_preferito_in_campo": "Centrocampista", "piede_dominante": "Destro"}`;
   - fine onboarding: `PATCH /rest/v1/account?id=eq.<id>` con
     `{"stato_onboarding": "completato"}`.

   In alternativa l'account si crea a mano dall'app (registrazione + onboarding
   come Giocatore, ruolo Centrocampista, piede Destro). Nello spike e' andata
   cosi': la creazione via script dal Mac di prova e' stata bloccata dal
   controllo dei permessi dell'assistente (scrittura su un backend condiviso),
   quindi l'account e' stato creato a mano dall'app e poi verificato con un
   login e una lettura via REST (ruolo Giocatore, onboarding completato).

5. Avvia l'emulatore e aspetta che il boot sia completo (un test lanciato a
   meta' boot fallisce):

   ```bash
   emulator -avd Medium_Phone_API_37.0 -no-snapshot-load &
   adb wait-for-device
   ```

## Comando unico

Dalla radice del repo:

```bash
patrol test --device emulator-5554 -t patrol_test/utenza/tc_1_3_autenticazione_test.dart --dart-define-from-file=config.json --dart-define=KICKLY_TEST_EMAIL=<email> --dart-define=KICKLY_TEST_PASSWORD=<password>
```

`--device` serve quando sono collegati piu' dispositivi (sul Mac ci sono sempre
anche `macos` e `chrome`): senza, Patrol chiede in modo interattivo quale usare.
`<email>` e `<password>` sono quelle della pre-condizione del TC in
`C12_TCS.md`. Le credenziali dell'account di test si passano con
`--dart-define` e non stanno nel codice del test; se mancano il test fallisce con un messaggio che spiega il comando.

## Dove stanno i test

- Cartella: `patrol_test/<sottosistema>/` (stessi sottosistemi di
  `lib/features/`), ad es. `patrol_test/utenza/tc_1_3_autenticazione_test.dart`.
- Nome del test: come in `docs/test/README.md`, `tc_<g>_<f>_<n>_descrizione`
  (es. `tc_1_3_4_login_corretto_mostra_dashboard`), con preparazione ed esito
  atteso nei commenti.
- Configurazione di Patrol: sezione `patrol:` di `pubspec.yaml` (nome dell'app e
  package Android) e, lato Android, `android/app/build.gradle.kts` (runner
  `PatrolJUnitRunner`, `clearPackageData`, orchestrator) e
  `android/app/src/androidTest/java/it/unisa/kickly/kickly/MainActivityTest.java`
  (richiesto dalla documentazione di Patrol 4.x).
- `patrol_test/test_bundle.dart` e' generato da Patrol a ogni esecuzione e non
  va committato.

## Test RSVP (KCK-334, TC_3.2_1, 3.2_4, 3.2_5, 3.2_6; TC_3.2_2 e 3.2_3 non automatizzati, KCK-380)

I test in `patrol_test/partite/tc_3_2_*` non usano fixture condivise: ogni test
crea con `ScenarioRsvp` (in `dati_prova_rsvp.dart`) account fittizi, partita,
prenotazione e partecipazioni richieste dalla pre-condizione del TC, e li
elimina a fine test. Servono quindi Supabase locale e la service role, come per
gli altri test di sistema:

```bash
patrol test --device emulator-5554 -t patrol_test/partite/tc_3_2_1_rsvp_duplicato_test.dart --dart-define-from-file=config.json
```

`config.json` deve puntare a Supabase locale (porta 54321) e contenere
`KICKLY_TEST_SERVICE_ROLE_KEY`; il setup rifiuta qualsiasi altro URL.

## Test creazione partita (KCK-333, TC_3.1_1...9)

I test in `patrol_test/partite/tc_3_1_*` seguono lo stesso schema dei test RSVP:
`ScenarioCreazionePartita` (in `dati_prova_creazione_partita.dart`) crea per
ogni test Giocatore, Gestore e "Campo Milone Sarno" (60,00 €, aperto
09:00-23:00), con in piu' uno slot gia' prenotato (TC_3.1_6) o la lega
"Amici del Calcetto" di cui il Giocatore e' membro (TC_3.1_9), e li elimina a
fine test. Servono quindi Supabase locale e la service role.

Le date della TCS (10/11, 15/12 e 16/12/2026) sono relative a oggi: "data
passata" = 25 giorni fa alle 19:00, "slot libero" = tra 10 giorni alle 20:00,
"slot della lega" = tra 11 giorni alle 20:00. Cosi' i test restano validi anche
dopo il 15/12/2026. TC_3.1_7 usa la modalita' aereo dell'emulatore, come TC_4.1.

```bash
patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_8_creazione_partita_pubblica_test.dart \
  --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
```

## Backend locale (obbligatorio per i test che si preparano i dati)

I test che creano o cancellano dati da soli usano la service role e quindi
girano **solo** sul Supabase locale, mai sul progetto online: oggi TC_1.1_4,
TC_1.1_7 e TC_1.1_8 (KCK-328), i test RSVP (TC_3.2) e i test RF_POS_1 (TC_4.1). Il test rifiuta di
partire se `SUPABASE_URL` non e' locale (host `127.0.0.1`, `localhost` o
`10.0.2.2`, porta 54321). Servono Docker Desktop e la Supabase CLI.

1. Dalla radice del repo avvia il backend, che applica le migration:

   ```bash
   supabase start
   supabase status
   ```

   `supabase status` stampa l'URL, la chiave anon/publishable e la
   `service_role`.

2. Crea un config **fuori dal repo** (es. `~/kickly-test/config.emulatore.json`):

   ```json
   {
     "SUPABASE_URL": "http://10.0.2.2:54321",
     "SUPABASE_ANON_KEY": "<anon/publishable di supabase status>",
     "KICKLY_TEST_SERVICE_ROLE_KEY": "<service_role di supabase status>"
   }
   ```

   L'emulatore vede il computer all'indirizzo `10.0.2.2`. La chiave e'
   quella del Supabase locale (valida solo sul tuo computer), ma non va
   comunque mai scritta in repo, ticket o commit.

3. Android blocca l'HTTP in chiaro: serve un `network_security_config`
   **solo per la build di debug** (`android/app/src/debug/`) che lo permetta
   verso `10.0.2.2`. Non e' nel repo: tienilo come modifica locale e non
   committarlo.

4. Lancia il test con quel config. Il test cancella e ricrea da solo i propri
   dati: non serve nessuna pulizia manuale tra un lancio e l'altro.

   ```bash
   patrol test --device emulator-5554 \
     -t patrol_test/utenza/tc_1_1_8_conferma_ruolo_gestore_test.dart \
     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
   ```

   Per verificare la ripetibilita' di KCK-328 lancia due volte di seguito
   TC_1.1_8, TC_1.1_7 e TC_1.1_4, in qualsiasi ordine: l'esito deve essere lo
   stesso (TC_1.1_8 resta rosso finche' il bug KCK-376 non e' risolto).

I test che non scrivono dati (per esempio TC_1.1_1...6) girano anche sul
progetto online con il `config.json` descritto sopra.

## Pagamenti (RF_PAG_1, RF_PAG_2, RF_PAG_3)

I test in `patrol_test/pagamenti/` girano sul Supabase locale con la funzione
`pagamenti` in esecuzione e la **sandbox Stripe in modalita' test**. Oltre al
backend locale della sezione precedente servono:

1. La funzione, con un file di variabili fuori dalla repo: `STRIPE_SECRET_KEY`
   (chiave `sk_test_`) e gli URL di ritorno sono nel `README.md` della
   funzione; `STRIPE_WEBHOOK_SECRET` (un valore a scelta, uguale a quello del
   config dei test) lo legge `index.ts`:

   ```bash
   npx supabase@3.2.0 functions serve pagamenti --env-file <file-env>
   ```

2. I due segreti del Vault locale (`kickly_url_funzioni` e
   `kickly_chiave_service_role`, script nel `README.md` della funzione): senza
   di essi la conferma della partita funziona ma l'accredito non parte
   (TC_5.2_4). `supabase db reset` li cancella.
3. Nel config locale, oltre a `SUPABASE_URL` (per questi test
   `http://127.0.0.1:54321`, non `10.0.2.2`), alla chiave anon e alla
   `KICKLY_TEST_SERVICE_ROLE_KEY`:
   `KICKLY_TEST_STRIPE_WEBHOOK_SECRET` (lo stesso valore di
   `STRIPE_WEBHOOK_SECRET`) e, facoltativo, `KICKLY_TEST_STRIPE_ACCOUNT_ID`
   (id `acct_...` di un account Connect di test, serve a TC_5.2_4).
4. `adb reverse tcp:54321 tcp:54321` dopo ogni avvio dell'emulatore.

| TC | File | Come si produce l'esito del fornitore |
|---|---|---|
| TC_5.1_5, TC_5.1_7 | `tc_5_1_5_7_esito_pagamento_test.dart` | l'app crea una vera Checkout Session sulla sandbox; il test non paga ma consegna alla funzione l'evento firmato che manderebbe Stripe (`firma_webhook_stripe.dart`) e riporta l'app in primo piano |
| TC_5.1_6 | `tc_5_1_5_7_esito_pagamento_test.dart` | modalita' aereo prima di «Conferma e paga» |
| TC_5.2_3 | `tc_5_2_3_accredito_rifiutato_test.dart` | account di pagamento del Gestore con un id che Stripe non conosce |
| TC_5.3_3 | `tc_5_3_3_rimborso_rifiutato_test.dart` | quote versate su una Checkout Session inesistente |

TC_5.3_4 (rimborso confermato) resta non eseguito: serve un pagamento Stripe di
test davvero completato sulla pagina di Checkout, che si apre nel browser.

Comando di esempio:

```bash
patrol test --device emulator-5554 \
  -t patrol_test/pagamenti/tc_5_1_5_7_esito_pagamento_test.dart \
  --dart-define-from-file=$HOME/kickly-test/config.locale.json
```

## Problemi incontrati

- **Docker assente**: il piano iniziale prevedeva Supabase locale; sul Mac di
  prova Docker non c'e', quindi si e' passati al progetto online del team (il
  backend locale resta documentato come alternativa).
- **`MainActivityTest.java` ancora richiesto** in Patrol 4.x: va creato nel
  package dell'app (`it.unisa.kickly.kickly`), altrimenti `MainActivity` non
  si risolve.
- **Scelta interattiva del dispositivo**: con emulatore, macOS e Chrome
  disponibili `patrol test` chiede quale usare e, senza terminale interattivo,
  resta bloccato in attesa. Risolto con `--device emulator-5554`.
- **`ANDROID_HOME` non impostata**: `patrol doctor` la segnala; la build
  funziona comunque perche' Gradle trova l'SDK da `android/local.properties`.
- **Avvisi non bloccanti** durante la build: Java 25 ("can cause issues on
  Android", consigliati 17 o 21) e plugin `patrol` che applica il Kotlin Gradle
  Plugin (Flutter avvisa che in futuro non sara' piu' supportato). Nessun
  effetto nello spike.
- **Avvio dell'app nel test**: la documentazione di Patrol consiglia di non
  chiamare `runApp()` nel test ma di replicare `main()` con `$.pumpWidget()`.
  Per non toccare `lib/` il test chiama `main()` dell'app: sull'emulatore
  l'app si avvia e il flusso arriva fino al login senza problemi.

## Limiti

- iOS non provato: sul Mac di prova manca la configurazione Xcode per Patrol
  (servono anche il setup iOS della documentazione e `ideviceinstaller` per i
  dispositivi fisici).
- La CI non esegue Patrol: i test in `patrol_test/` girano solo in locale con un
  emulatore e un backend raggiungibile.
- `scripts/tracciabilita.sh` cerca i test solo in `test/`: un TC coperto solo da
  un test Patrol non risulta tracciato.
- Il test usa un backend condiviso (progetto online): l'account di test deve
  esistere e restare con onboarding completato; chi lo modifica rompe il test.

## Esito dello spike

Data: 04/12/2026.

- Build dei due APK (`patrol build android`): riuscita, circa 2 min 30 s la
  prima volta.
- Prima esecuzione sull'emulatore API 37, senza account di test sul backend:
  l'app si avvia, il test apre la schermata di accesso, inserisce email e
  password e preme «Accedi»; fallisce sull'oracolo (la dashboard non compare
  entro 10 s) perche' l'account non esiste ancora. Durata 99 s in tutto
  (46 s di esecuzione del test). Patrol, orchestrator e API 37 funzionano.
- Esecuzioni con l'account di test creato (stesso comando unico, con
  `--device emulator-5554`), due verdi di fila:

  | Esecuzione | Esito | Build APK | Esecuzione test | Totale comando |
  |---|---|---|---|---|
  | 1 | 1/1 verde | 3,7 s | 48 s | 67 s |
  | 2 | 1/1 verde | 3,5 s | 30 s | 41 s |
| 3, dopo la revisione del tester | 1/1 verde | - | 23 s | 36 s |

  Dopo la revisione del tester l'oracolo e' piu' preciso: il test verifica
  che l'app parta dalla schermata iniziale (utente non autenticato), che
  compaia la Home della dashboard con la card del Giocatore «Marco Rossi»
  (UI_6), che la schermata di accesso sparisca e che il token di sessione sia
  salvato nel Secure Storage.

- `dart format .`, `flutter analyze` e `flutter test` restano verdi.
- Esito: **GO**. Patrol 4.12 con patrol_cli 4.10 funziona con Flutter 3.47.0
  sull'emulatore Android API 37, e il test `tc_1_3_4` rispetta l'oracolo della
  TCS senza modifiche a `lib/`.

### Scostamenti dal piano iniziale

- Backend: progetto Supabase online invece di Supabase locale (Docker assente).
- Comando unico con `--device emulator-5554`, per non far chiedere a Patrol il
  dispositivo in modo interattivo.
- Il test avvia l'app chiamando `main()`, anche se la documentazione di Patrol
  consiglia `$.pumpWidget()`: funziona e non richiede modifiche a `lib/`.
- `patrol_test/test_bundle.dart` viene generato a ogni esecuzione: come
  consiglia la documentazione di Patrol, e' stato aggiunto a `.gitignore`.
- Account di test creato a mano dall'app (vedi "Preparazione").
