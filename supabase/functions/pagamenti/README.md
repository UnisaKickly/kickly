# Edge Function `pagamenti` (KCK-225, KCK-325, KCK-323, KCK-361)

Collega l'account Stripe del Gestore del Campo (`onboarding_gestore`, D3) e crea
la Checkout Session per versare una Quota (`crea_pagamento`, RF_PAG_1,
UC_PAG_1). Dispone inoltre il transfer dell'importo netto al Gestore
(`disponi_accredito`, RF_PAG_2) e rimborsa le quote versate di una partita
annullata (`rimborsa_quote`, RF_PAG_3). Ogni 5 minuti un job `pg_cron` chiama
`annulla_per_scadenza`, che annulla le partite con una quota scaduta e ne
rimborsa le quote versate (D6, D25, RNF_PRE_3, KCK-361). Funziona solo in
**modalità test** di Stripe: la funzione rifiuta qualsiasi chiave che non inizi
con `sk_test_`.

La chiave segreta di Stripe resta solo sul server (DG1, SDD v1.4 §1.3 e §3.3).
Nessun dato di carta o IBAN passa dall'app: il Giocatore paga sulla pagina
Checkout di Stripe.

Fuori da questo ticket:

- il webhook che porta la Transazione a `completata` o `fallita` e la Quota a
  `versata` (KCK-231);
- la conferma della partita e le notifiche, gestite dal flusso chiamante.

## Azioni

Tutte le richieste sono `POST` con un corpo JSON e, nell'header `Authorization`,
il JWT dell'utente. Fa eccezione `annulla_per_scadenza`, che accetta solo la
chiave service role (vedi
[Annullamento per scadenza](#annullamento-per-scadenza-job-pg_cron)).

| Azione                 | Corpo                                                             | Risposta                                                                                                   |
| ---------------------- | ----------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| `onboarding_gestore`   | `{ "azione": "onboarding_gestore" }`                              | `{ "url": ... }`: pagina di onboarding ospitata da Stripe                                                  |
| `crea_pagamento`       | `{ "azione": "crea_pagamento", "quota_id": "<uuid>" }`            | `{ "url": ... }`: pagina Checkout di Stripe                                                                |
| `disponi_accredito`    | `{ "azione": "disponi_accredito", "prenotazione_id": "<uuid>" }`  | `{ "esito": "accredito_disposto" }`                                                                        |
| `rimborsa_quote`       | `{ "azione": "rimborsa_quote", "partita_id": "<uuid>" }`          | `{ "esito": "rimborso_disposto", "quote_rimborsate": N, "totale": X }`                                     |
| `annulla_per_scadenza` | `{ "azione": "annulla_per_scadenza" }` (solo chiave service role) | `{ "esito": "giro_completato", "partite_annullate": N, "partite_rimborsate": N, "partite_con_errore": N }` |

Gli importi non si mandano: quello del pagamento viene letto da `quota.importo`;
il netto dell'accredito viene letto da `prenotazione.netto_gestore`. Per
disporre l'accredito il server verifica che la partita sia `Completa`, tutte le
quote risultino `versata` e il Gestore abbia un account Stripe collegato. Gli
importi dei rimborsi sono quelli delle quote (`quota.importo`).

## Codici di errore

Ogni risposta di errore ha la forma `{ "codice": ..., "errore": ... }`. Il campo
`codice` è stabile e l'app decide da lì cosa mostrare; `errore` è un testo
tecnico. I testi per il Giocatore arrivano con KCK-214.

| Codice                               | Stato HTTP | Quando                                                                                                                                                                                                                                                                                  |
| ------------------------------------ | ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `richiesta_non_valida`               | 400        | il corpo non è un oggetto JSON (anche un array), oppure manca `quota_id` / `prenotazione_id` / `partita_id` valido: in quel caso il DB non viene letto                                                                                                                                  |
| `azione_non_valida`                  | 400        | `azione` assente o diversa da `onboarding_gestore`, `crea_pagamento`, `disponi_accredito`, `rimborsa_quote` e `annulla_per_scadenza`                                                                                                                                                    |
| `non_autenticato`                    | 401        | JWT assente o non valido                                                                                                                                                                                                                                                                |
| `non_gestore`                        | 403        | `onboarding_gestore` chiamato da un utente che non è Gestore del Campo                                                                                                                                                                                                                  |
| `attore_non_autorizzato`             | 403        | l'utente non è partecipante confermato, organizzatore della partita o Gestore proprietario del campo; per `rimborsa_quote`, l'utente non è l'organizzatore della partita; `annulla_per_scadenza` chiamata con un JWT utente, oppure un'altra azione chiamata con la chiave service role |
| `quota_non_trovata`                  | 404        | la Quota non esiste o appartiene a un altro Giocatore                                                                                                                                                                                                                                   |
| `prenotazione_non_trovata`           | 404        | la prenotazione dell'accredito non esiste                                                                                                                                                                                                                                               |
| `partita_non_trovata`                | 404        | la partita del rimborso non esiste                                                                                                                                                                                                                                                      |
| `metodo_non_ammesso`                 | 405        | metodo diverso da `POST` e `OPTIONS`                                                                                                                                                                                                                                                    |
| `non_iscritto`                       | 409        | la Partecipazione della Quota non è `confermata` (UC_PAG_1)                                                                                                                                                                                                                             |
| `partita_non_completa`               | 409        | la Partita non è nello stato `Completa`                                                                                                                                                                                                                                                 |
| `quota_gia_versata`                  | 409        | `stato_versamento` = `versata`                                                                                                                                                                                                                                                          |
| `quota_rimborsata`                   | 409        | `stato_versamento` = `rimborsata`                                                                                                                                                                                                                                                       |
| `termine_scaduto`                    | 409        | il termine di versamento è passato (UC_PAG_1)                                                                                                                                                                                                                                           |
| `quote_non_versate`                  | 409        | non tutte le quote della partita associata alla prenotazione risultano `versata`                                                                                                                                                                                                        |
| `gestore_non_collegato`              | 409        | il Gestore della prenotazione non ha un account Stripe collegato                                                                                                                                                                                                                        |
| `accredito_gia_disposto`             | 409        | esiste già un accredito non fallito per la prenotazione, oppure una richiesta concorrente lo ha registrato                                                                                                                                                                              |
| `partita_non_annullata`              | 409        | `rimborsa_quote` su una partita che non è nello stato `Annullata`                                                                                                                                                                                                                       |
| `nessuna_quota_versata`              | 409        | la partita annullata non ha quote `versata`: non parte nessun rimborso (TC_5.3_2)                                                                                                                                                                                                       |
| `rimborso_non_ammesso`               | 409        | esiste già un accredito non fallito al Gestore per la prenotazione della partita (caso non coperto dal RAD, da decidere con i PM)                                                                                                                                                       |
| `pagamento_in_verifica`              | 409        | la Quota ha un pagamento `completata`, oppure la sessione `in_attesa` risulta `complete` su Stripe: si attende il webhook di KCK-231                                                                                                                                                    |
| `pagamento_in_corso`                 | 409        | richiesta concorrente (conflitto 23505) senza un pagamento `in_attesa` da riusare, o con la sessione dell'altra richiesta scaduta: un nuovo tentativo funziona                                                                                                                          |
| `configurazione_non_valida`          | 500        | manca una variabile d'ambiente, uno dei quattro URL è assente o non valido, oppure la chiave non è `sk_test_`. È l'unica risposta senza header CORS, perché l'origine si ricava dalla configurazione                                                                                    |
| `errore_interno`                     | 500        | errore inatteso del server: DB o autenticazione non raggiungibili, importo non numerico, `stato_versamento` non ammesso dal CHECK                                                                                                                                                       |
| `rimborso_rifiutato`                 | 502        | Stripe ha rifiutato un rimborso (risposta 4xx, oppure rimborso `failed` o `canceled`): le quote già rimborsate restano `rimborsata`, le altre restano `versata` e si possono ritentare (TC_5.3_3)                                                                                       |
| `servizio_pagamento_non_disponibile` | 502        | Stripe ha risposto con un errore o non è raggiungibile (E2), compreso un 404 diverso da `resource_missing`                                                                                                                                                                              |

In `crea_pagamento` i controlli sulla Quota seguono quest'ordine e si ferma al
primo che fallisce: `quota_non_trovata`, poi `quota_gia_versata` /
`quota_rimborsata`, poi `non_iscritto`, `partita_non_completa` e
`termine_scaduto`. Lo stato del versamento viene prima della partita perché D8
vuole "Quota già versata" per una Quota versata, qualunque sia lo stato della
partita (TF_PAG_07).

## Chiave di idempotenza del pagamento

`crea_pagamento` manda a Stripe l'header `Idempotency-Key` con il valore
`pagamento_<quota_id>_<n>_<finestra>`:

- `n` è il numero di pagamenti `fallita` già registrati per la Quota, quindi
  dopo un pagamento fallito la chiave cambia e il Giocatore può riprovare;
- `finestra` è `Math.floor(adesso / 600000)`, cioè una finestra di 10 minuti.

Due richieste ripetute nella stessa finestra ricevono da Stripe la stessa
sessione, quindi non c'è un doppio addebito (DG2).

La finestra serve perché Stripe conserva per 24 ore la risposta associata a una
chiave, **anche se era un errore 500**. Senza finestra, dopo un 500 ogni nuovo
tentativo riceverebbe lo stesso errore per un giorno intero.

Tra due finestre diverse non nascono due URL validi per la stessa Quota:

- se la Quota ha già un pagamento `completata`, la funzione risponde "pagamento
  in verifica" senza chiamare Stripe (si attende il webhook di KCK-231);
- se ne ha uno `in_attesa`, riusa la sua sessione: stesso URL se è aperta,
  "pagamento in verifica" se è completa, nuova sessione solo se è scaduta;
- se due richieste concorrenti superano insieme questi controlli, l'indice
  univoco su `transazione` (un solo pagamento non fallito per Quota, D27) fa
  scattare il conflitto e la funzione restituisce la sessione già registrata.

Su Stripe possono restare sessioni Checkout orfane, cioè create ma mai
registrate in `transazione`. Succede con richieste in finestre diverse (perde
quella che va in conflitto) o con un 500 di Stripe che ha comunque creato la
sessione. Nessun Giocatore riceve il loro URL e non addebitano nulla. Il webhook
di KCK-231 deve comunque accettarle.

## Chiave di idempotenza dell'onboarding

`onboarding_gestore` crea l'account Stripe del Gestore con la chiave
`onboarding_<account_id>_<finestra>`. La finestra è la stessa del pagamento:
`Math.floor(adesso / 600000)`, con la stessa costante e lo stesso orologio.

Il motivo è lo stesso: senza finestra, un errore 500 su `POST /v1/accounts`
resterebbe legato alla chiave per 24 ore e il Gestore non potrebbe collegare
l'account per un giorno intero.

Un account creato su Stripe ma non salvato può restare orfano se l'errore cade a
cavallo di due finestre. In modalità test non ha effetti. Appena l'id è salvato
in `gestore_campo.id_account_pagamenti`, i tentativi successivi riusano
quell'account e non ne creano altri.

## Idempotenza dell'accredito

`disponi_accredito` invia a Stripe la chiave `accredito_<prenotazione_id>`. Una
transazione di accredito già registrata impedisce di avviare un nuovo transfer;
richieste ripetute o concorrenti usano la stessa chiave, così Stripe restituisce
lo stesso transfer. La tabella rende inoltre univoco il riferimento esterno del
transfer. Se Stripe crea il transfer ma la registrazione nel DB fallisce, il
retry deve riusare la stessa chiave entro il periodo di conservazione di Stripe
(24 ore).

## Rimborso delle quote

`rimborsa_quote` controlla nell'ordine `richiesta_non_valida`,
`partita_non_trovata`, `attore_non_autorizzato` (solo l'organizzatore),
`partita_non_annullata`, `nessuna_quota_versata` e `rimborso_non_ammesso`. Poi,
per ogni quota `versata`:

1. legge il pagamento `completata` della quota e, dalla sua Checkout Session
   (`riferimento_esterno`), il `payment_intent`;
2. chiede a Stripe il rimborso (`POST /v1/refunds`) con la chiave
   `rimborso_<id del pagamento>`;
3. registra la Transazione `rimborso` `completata` con
   `transazione_originaria_id` = pagamento originario;
4. porta la Quota a `rimborsata`.

La chiave legata al pagamento originario fa sì che una richiesta ripetuta riceva
da Stripe lo stesso rimborso (DG2); l'unicità di `riferimento_esterno` impedisce
di registrarlo due volte. Come per l'accredito, se Stripe rimborsa ma la
registrazione nel DB fallisce, il nuovo tentativo deve arrivare entro le 24 ore
di conservazione della chiave.

## Annullamento per scadenza (job pg_cron)

La migration `20261203201800_kck_361_annullamento_scadenza.sql` installa
`pg_cron` e `pg_net` e pianifica il job `kickly_annulla_per_scadenza` ogni 5
minuti (`*/5 * * * *`). Il job esegue
`public.invoca_annullamento_per_scadenza()`, che legge dal Vault URL e chiave
**a ogni giro** e chiama questa funzione con `net.http_post`
(`timeout_milliseconds` = 60000: il default di pg_net 0.20.4, la versione
installata, è 5000). Se un segreto manca il giro fallisce con l'errore
`annullamento per scadenza: segreti ... mancanti nel Vault`, visibile in
`cron.job_run_details`; né l'URL né la chiave compaiono nei messaggi. Per questo
`db reset` e `test db` non richiedono segreti.

L'azione `annulla_per_scadenza`:

1. si accetta solo se l'header `Authorization` contiene esattamente
   `SUPABASE_SERVICE_ROLE_KEY` dell'ambiente (confronto delle impronte SHA-256 a
   tempo costante; i claim del token non vengono letti, `verify_jwt` è `false`);
2. chiama `public.annulla_partite_per_scadenza()`: ogni partita `Completa` con
   almeno una quota `da_versare` il cui `termine_versamento` è passato (il
   termine è della quota) passa ad `Annullata` e lo slot a `liberato` con
   `scadenza_blocco` NULL, nella stessa transazione e con `FOR UPDATE` sulla
   partita, come il trigger di conferma di KCK-317. La condizione
   `stato = 'Completa'` rende l'operazione idempotente. Se fallisce, risponde
   500 e non tenta i rimborsi;
3. chiama `public.partite_annullate_da_rimborsare(20)`: al massimo 20 partite
   (`MAX_PARTITE_PER_GIRO`) `Annullata` con quote ancora `versata`, dalla più
   recente (`data_ora` decrescente). Sono comprese quelle annullate nei giri
   precedenti e quelle in cui una Checkout Session aperta prima del termine è
   stata pagata dopo l'annullamento (nessun `expires_at`, D25, decisione dei PM
   su KCK-361). **Non** sono comprese le partite con un accredito non fallito al
   Gestore: quelle non vengono rimborsate (caso non coperto dal RAD, D6,
   decisione dei PM su KCK-361);
4. per ogni partita applica gli stessi passi di `rimborsa_quote` (stessa chiave
   Stripe `rimborso_<id del pagamento>`, quindi niente doppi rimborsi). Un
   errore su una partita non ferma le altre: il log riporta solo l'id della
   partita e l'esito o lo stato HTTP di Stripe. "Nessuna quota versata" non è un
   errore (TC_5.3_2).

Se ci sono almeno 20 partite i cui rimborsi Stripe rifiuta sempre, le altre
aspettano: sono da controllare a mano.

Un rimborso `failed` o `canceled` ritentato con la stessa chiave di idempotenza
riceve da Stripe lo stesso esito per circa 24 ore, quindi il nuovo tentativo
effettivo avviene solo dopo quel periodo (comunque entro i 5 giorni di
RNF_PRE_3).

Le tre funzioni SQL sono `SECURITY DEFINER` con `search_path = ''`; `EXECUTE` è
revocato a `PUBLIC`, `anon` e `authenticated` e concesso solo a `service_role`.

### Chi può eseguire il wrapper

Il job gira come `postgres` (`cron.job.username`), che è il proprietario delle
funzioni. La `REVOKE` da `PUBLIC`, `anon` e `authenticated` non tocca il
privilegio del proprietario: verificato in locale con
`has_function_privilege('postgres', 'public.invoca_annullamento_per_scadenza()', 'EXECUTE')`
= `true`, e con la chiamata del wrapper da `postgres`. Via REST `anon` riceve
`42501 permission denied`, `service_role` può chiamarlo.

### Chi può leggere lo schema `net`

Finché il worker di pg_net non invia la richiesta, la riga di
`net.http_request_queue` contiene gli header, compreso
`Authorization: Bearer <chiave service role>` (verificato in locale). Con
l'installazione predefinita di pg_net 0.20.4 il proprietario delle tabelle è
`supabase_admin` e **`PUBLIC` ha tutti i privilegi** su `net.http_request_queue`
e `net._http_response`; `anon`, `authenticated` e `service_role` hanno `USAGE`
sullo schema. Lo schema `net` però non è esposto dalla Data API
(`[api] schemas = ["public", "graphql_public"]` in `config.toml`), quindi i
client dell'app non lo possono leggere: servirebbe una connessione diretta al
database. `net._http_response` conserva solo la risposta, non gli header della
richiesta. Sul progetto remoto va fatto lo stesso controllo (Dashboard,
Settings, API: lo schema `net` non deve comparire tra quelli esposti).

### Segreti nel Vault (progetto remoto)

Li inserisce, una volta sola, chi amministra il progetto Supabase remoto, dallo
SQL Editor della Dashboard. Non vanno mai nella repo, nelle PR, nei ticket o in
chat:

```sql
select vault.create_secret('https://<ref-progetto>.supabase.co/functions/v1', 'kickly_url_funzioni');
select vault.create_secret('<chiave service role>', 'kickly_chiave_service_role');
```

La chiave deve essere **lo stesso valore** di `SUPABASE_SERVICE_ROLE_KEY` che il
runtime delle Edge Functions fornisce alla funzione (la chiave service role
legacy, in formato JWT); se non coincide la funzione risponde `non_autenticato`.
Per cambiarla:
`select vault.update_secret(id, '<nuovo valore>') from vault.secrets where name = 'kickly_chiave_service_role';`.
Per controllare i giri:
`select * from cron.job_run_details order by start_time desc limit 10;` e
`select status_code, timed_out, error_msg from net._http_response order by id desc limit 10;`.

In locale (facoltativo, `db reset` cancella i segreti) l'URL raggiungibile dal
container del database è `http://supabase_kong_kickly:8000/functions/v1` e la
chiave è `SERVICE_ROLE_KEY` di `npx supabase@3.2.0 status`.

## Variabili d'ambiente

| Variabile                    | Uso                                                                                       |
| ---------------------------- | ----------------------------------------------------------------------------------------- |
| `STRIPE_SECRET_KEY`          | chiave segreta di **test** (`sk_test_...`)                                                |
| `STRIPE_SUCCESS_URL`         | ritorno dalla Checkout dopo il pagamento. La sua origine è anche l'unica ammessa dal CORS |
| `STRIPE_CANCEL_URL`          | ritorno dalla Checkout se il Giocatore annulla                                            |
| `STRIPE_ACCOUNT_RETURN_URL`  | ritorno dall'onboarding del Gestore                                                       |
| `STRIPE_ACCOUNT_REFRESH_URL` | link di onboarding scaduto, da rigenerare                                                 |

`SUPABASE_URL` e `SUPABASE_SERVICE_ROLE_KEY` li fornisce il runtime delle Edge
Functions. `SUPABASE_SERVICE_ROLE_KEY` serve anche a riconoscere il job di
`annulla_per_scadenza`.

## Prova in locale

### Prerequisiti

1. Un account Stripe personale in **modalità test**.
2. In quell'account va **attivato Connect** e **completato il profilo della
   piattaforma** (Dashboard Stripe, sezione Connect). Senza questo passo
   `POST /v1/accounts` fallisce e `onboarding_gestore` risponde 502.
3. Supabase CLI lanciata con `npx supabase@3.2.0`, la stessa versione della CI.
   Database locale: `npx supabase@3.2.0 start` e `npx supabase@3.2.0 db reset`.
4. Su Fedora con SELinux attivo, una volta sola dalla radice della repo:

   ```sh
   chcon -R -t container_file_t supabase/functions
   ```

   Senza questo passo il container delle Edge Functions non può leggere i file e
   la funzione si ferma con `BOOT_ERROR` "failed to determine entrypoint".

### Passi

1. Crea un file di variabili **fuori dalla repo**, per esempio
   `~/.config/kickly/pagamenti.env`. Inserisci le cinque variabili della tabella
   e, come `STRIPE_SECRET_KEY`, la tua chiave di test personale, copiata dalla
   Dashboard Stripe (Sviluppatori, Chiavi API). Non copiare mai questo file
   nella repo e non incollare la chiave in issue, PR o chat.
2. Avvia la funzione:

   ```sh
   npx supabase@3.2.0 functions serve pagamenti --env-file ~/.config/kickly/pagamenti.env
   ```

3. Chiama `crea_pagamento` con il JWT di un Giocatore che ha una Quota
   `da_versare` in una partita `Completa`. Apri l'URL restituito e paga con la
   carta di test **4242 4242 4242 4242**, una data di scadenza futura, un CVC
   qualsiasi di 3 cifre e un CAP qualsiasi.
4. Chiama `onboarding_gestore` con il JWT di un Gestore del Campo. Apri l'URL
   restituito e completa l'onboarding con i dati di test che propone Stripe.

## Test

I test usano Stripe e il DB finti, quindi non serve nessuna chiave:

```sh
deno test --allow-env --allow-net supabase/functions/pagamenti
```
