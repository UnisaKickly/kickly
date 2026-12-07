# Decisioni sui punti non coperti dal RAD

Questo documento raccoglie le decisioni prese dal team per coprire i punti non specificati nei requisiti funzionali del RAD. **Il RAD e l'SDD restano invariati.**

---

## D1 – Conclusione della partita

* **Problema:** Il RAD dice che "il sistema rileva la conclusione del match" ma nessun RF la descrive.
* **Decisione:** La partita passa a Conclusa da sola quando l'ora di fine e' passata (job pianificato su Supabase, ad es. pg_cron, oppure controllo a lettura nel Control; la scelta viene fatta nel piano del ticket che implementa, non in questo file). Al passaggio si apre la VotazioneMVP e si crea la Notifica di apertura sondaggio. Nessuna nuova schermata e nessuno stato nuovo: usa solo gli stati dello statechart.
* **Ticket coinvolti:** KCK-259 (RF_POS_1, Control del voto MVP), KCK-200 (RF_POS_1, schermate); caso d'uso UC_MVP_1

---

## D2 – Inserimento di gol e assist

* **Problema:** Nessun RF dice come si inseriscono gol e assist (campi di Partecipazione).
* **Decisione:** L'Organizzatore li inserisce per ogni partecipante in DettaglioPartita, solo a partita Conclusa; si implementa in RF_POS_2. Se l'inserimento previsto in RF_POS_2 non viene fatto, classifica e dashboard mostrano gol e assist a 0: e' un comportamento accettato. Non creare nuove entity.
* **Ticket coinvolti:** KCK-209, KCK-217

---

## D3 – Collegamento Stripe del Gestore

* **Problema:** Nessun RF descrive il collegamento dell'account Stripe del Gestore, ma serve all'accredito (RF_PAG_2).
* **Decisione:** Dentro la configurazione della struttura (RF_ACC_1) il Gestore avvia da DashboardGestore il collegamento Stripe (modalita' test) tramite l'azione onboarding_gestore della Edge Function pagamenti; l'identificativo ricevuto si salva in GestoreCampo.idAccountPagamenti. Se il Gestore non ha ancora collegato l'account l'accredito resta 'in attesa' e si completa al collegamento. Nessun dato di carta o IBAN nell'app (DG1). Il nome del metodo non e' nel RAD: viene proposto nel piano del ticket che implementa e fatto approvare.
* **Ticket coinvolti:** KCK-223, KCK-229

---

## D4 – Chi fornisce i dati alla Dashboard partite

* **Problema:** Il RAD prevede la Boundary Dashboard (tabella degli oggetti 3.4.4.1.1: "permette l'accesso alle proprie partite e alle partite pubbliche disponibili") ma non indica quale Control le fornisce l'elenco.
* **Decisione:** Lo fornisce GestionePartitaControl con metodi di sola consultazione (le mie partite; partite pubbliche con posti liberi), usando PartitaRepository e PartecipazioneRepository. Le statistiche della Player Card vengono dal Control di RF_POS_2. Nessuna classe nuova; RAD invariato.
  * **Metodi (KCK-367):** `visualizzaMiePartite(idGiocatore)` (organizzate e con presenza confermata, tutti gli stati) e `visualizzaPartitePubbliche()` (pubbliche, Aperta, non ancora iniziate). Per aprire DettaglioPartita da un elenco serve anche `visualizzaDettaglioPartita(partitaId)`, che rilegge la partita e legge Prenotazione (`PrenotazioneRepository.findByPartita`) e Campo (`GestioneCampiControl.visualizzaCampi`, dipendenza ammessa Partite -> Strutture di C16): restituisce partita, campo, tariffa oraria concordata e quota individuale assegnate dal database (D26). Nessuna classe e nessun metodo di repository nuovi; RAD invariato.
* **Ticket coinvolti:** KCK-264, KCK-235, KCK-203, KCK-209, KCK-367

---

## D5 – Tempo limite per annullare una partita

* **Problema:** RF_PAR_3 permette all'Organizzatore di annullare "entro un tempo limite prestabilito", ma il RAD non dice quanto vale ne' cosa succede oltre il limite.
* **Decisione:** Il limite e' 24 ore prima dell'inizio della partita (Partita.dataOra). Oltre il limite il comando di annullamento non e' disponibile in DettaglioPartita e una richiesta di annullamento viene rifiutata con un messaggio di errore: la partita resta nel suo stato, non parte nessuna notifica e lo slot resta prenotato. Vale per le guardie [entro termine] dello statechart.
* **Ticket coinvolti:** KCK-197, KCK-205; test frame TF_PAR_10, TF_PAR_11, TF_PAG_10, TF_PAG_12 (KCK-240)

---

## D6 – Chi possiede l'annullamento della partita

* **Problema:** L'azione gestisciAnnullamento() dello statechart non ha una classe; le tabelle degli oggetti del RAD danno l'annullamento sia a GestionePartitaControl sia a GestioneTransazioniControl.
* **Decisione:** gestisciAnnullamento() e' un metodo di GestionePartitaControl: porta la partita ad Annullata, fa liberare lo slot da PrenotazioneControl e chiede a GestioneTransazioniControl i rimborsi delle quote gia' versate (RF_PAG_3). Rispetta la dipendenza ammessa Partite -> Pagamenti di component.puml; non si aggiunge la dipendenza inversa. L'annullamento per scadenza del pagamento lo rileva il server (job o Edge Function, come in D1) e usa lo stesso flusso.
  * **Annullamento per scadenza (decisione dei PM su KCK-361):** un job `pg_cron` (motivato da RNF_PRE_3: il rimborso deve avvenire entro 5 giorni senza che nessuno apra l'app), eseguito ogni 5 minuti (frequenza decisa dai PM su KCK-361), chiama con `pg_net` l'azione `annulla_per_scadenza` della Edge Function `pagamenti`, autenticata con la chiave service role letta dal Vault a ogni giro. La funzione SQL `annulla_partite_per_scadenza()` porta ad Annullata la partita e libera lo slot nella stessa transazione; poi la Edge Function rimborsa le quote versate con gli stessi passi di `rimborsa_quote`. A ogni giro si ritentano i rimborsi di tutte le partite Annullata con quote `versata` (al massimo 20 per giro), saltando quelle con accredito gia' disposto al Gestore (caso non coperto dal RAD: nessun rimborso). Nessuna notifica di cancellazione in KCK-361.
  * **Slot liberato dal database (decisione dei PM su KCK-366):** `gestisciAnnullamento()` fa due scritture separate dal client (partita Annullata, poi `liberaSlot`) e una caduta di connessione tra le due lasciava lo slot bloccato, senza modo di liberarlo dall'app (un nuovo tentativo e' rifiutato con `PartitaNonAnnullabileException`). Il trigger `partita_libera_slot_se_annullata` (funzione `libera_slot_partita_annullata()`, migration `20261204171000_kck_366_libera_slot_annullamento.sql`) libera la `Prenotazione` (`stato_blocco = 'liberato'`, `scadenza_blocco` NULL) nella stessa transazione in cui `partita.stato` passa ad Annullata, per ogni origine dell'annullamento (organizzatore dall'app, job di KCK-361). Il flusso dell'app non cambia e `liberaSlot` resta valido: non fa nulla se lo slot e' gia' liberato. Non e' incluso il caso in cui fallisce il rimborso (partita Annullata con quote `versata`): va deciso a parte.
  * Come arriva la notifica di cancellazione agli iscritti lo propone il piano di KCK-197, nel rispetto delle dipendenze di component.puml.
* **Ticket coinvolti:** KCK-197, KCK-237, KCK-214, KCK-361, KCK-366

---

## D7 – Parametri non validi nella creazione della partita

* **Problema:** UC_PAR_1 non ha un flusso di errore per parametri mancanti o non validi.
* **Decisione:** Come in UC_ACC_1 E2 e UC_LEG_1 E1: il sistema mostra un messaggio di errore sul campo da correggere, non crea la partita e non verifica lo slot; l'utente resta su FormCreazionePartita. Sono non validi: un campo obbligatorio vuoto, data/ora nel passato, numero di partecipanti inferiore ai giocatori in campo della tipologia (es. meno di 10 per il 5vs5).
* **Ticket coinvolti:** KCK-235, KCK-241; test frame TF_PAR_12 (KCK-240)

---

## D8 – Messaggi per RSVP a capienza raggiunta e quota gia' versata

* **Problema:** Il RAD impedisce l'overbooking e il doppio versamento, ma non dice cosa vede il Giocatore.
* **Decisione:** RSVP con partita al completo: la risposta non viene registrata e il Giocatore vede "Partita al completo". Quota gia' versata: in DettaglioPartita il comando di pagamento non e' disponibile e compare "Quota gia' versata"; nessun nuovo addebito.
* **Ticket coinvolti:** KCK-248, KCK-254, KCK-214, KCK-220; test frame TF_PAR_06, TF_PAG_07 (KCK-240)

---

## D9 – Valori di statoAccount e statoOnboarding

* **Problema:** Il class diagram dice che gli attributi di stato sono String con un CHECK, ma il RAD non elenca i valori di `Account.statoAccount` e `Account.statoOnboarding`.
* **Decisione:** `statoOnboarding` ammette `in_corso` e `completato`: lo UC_ACC_1 prevede un onboarding che resta incompleto se l'utente abbandona (E3) e che al termine e' completato. `statoAccount` ammette `attivo` e `in_cancellazione`: RNF_L_1 chiede la cancellazione entro 30 giorni dalla richiesta, quindi serve uno stato intermedio. Alla creazione: `attivo` e `in_corso`. Nel DB sono due CHECK, in Dart due insiemi di costanti. Nessun altro valore senza chiedere ai PM.
* **Ticket coinvolti:** KCK-202, KCK-196; KCK-204 e KCK-212 (cancellazione account)

---

## D10 – Tipo di preferenzeNotifiche nel database

* **Problema:** Nel class diagram `Account.preferenzeNotifiche` e' String, ma la migration A lo aveva scritto come `jsonb`.
* **Decisione:** Si resta sul class diagram (regola 1 e regola generale di `class_diagram_sdd.md` §3): la colonna e' `text NOT NULL DEFAULT '{}'` e contiene le preferenze serializzate in JSON da `AccountRepository`. Nessuna modifica ai modelli. Se serviranno interrogazioni sul contenuto, si usa il cast `::jsonb` nella query, senza cambiare il tipo.
* **Ticket coinvolti:** KCK-202, KCK-196; RF_NOT_2

---

## D11 – Ruolo e specializzazione dell'Account

* **Problema:** `ruolo_account` e le tabelle `giocatore` e `gestore_campo` non sono legate nel database, mentre RF_ACC_1 e RF_ACC_2 dicono che la scelta del ruolo e' definitiva.
* **Decisione:** Il vincolo non si mette in un trigger della migration. `ruolo_account` resta nullo fino all'onboarding e lo imposta una sola volta il Control di registrazione, che crea nello stesso passo la riga di `giocatore` o di `gestore_campo`. Che il ruolo non si possa piu' modificare si garantisce con le policy RLS, che nel ticket RLS vietano l'aggiornamento di `ruolo_account` quando e' gia' valorizzato.
* **Ticket coinvolti:** KCK-202; KCK-250 (RF_ACC_2); ticket RLS
* **Aggiornamento (23/11/2026, KCK-226):** il vincolo si realizza con un trigger nella migration RLS e non con le policy, perche' una policy RLS non confronta il valore precedente con quello nuovo (decisione dei PM). Il trigger `account_ruolo_definitivo` (funzione `verifica_cambio_ruolo_account()`) rifiuta il cambio di `ruolo_account` quando `stato_onboarding` e' `completato`, e rifiuta il ritorno di `stato_onboarding` da `completato` a `in_corso`, che permetterebbe di aggirare la regola (D9 prevede solo `in_corso` -> `completato`). Finche' l'onboarding e' `in_corso` e non esiste ancora la riga di specializzazione il ruolo si puo' ancora modificare. Inoltre (decisione dei PM dopo la revisione di KCK-226) il database rifiuta, anche per il server, il cambio di `ruolo_account` se esiste gia' la riga di `giocatore` o di `gestore_campo`, l'inserimento in `giocatore` o `gestore_campo` se `ruolo_account` non corrisponde, e il passaggio di `stato_onboarding` a `completato` senza la riga di specializzazione corrispondente.

---

## D12 – Cancellazione dell'unico amministratore di una lega

* **Problema:** Il class diagram prevede 1..* amministratori per lega, ma la cancellazione dell'account dell'unico amministratore (RNF_L_1) puo' lasciare la lega senza amministratori, e il RAD non dice cosa succede.
* **Decisione:** La cancellazione dei dati personali non si blocca mai: la migration lascia quindi passare questo caso (come fa gia' il trigger di integrita', e la scelta e' da commentare in italiano nel codice SQL). Come si risolve la lega (promozione di un membro o cancellazione della lega) lo decide `CancellazioneAccountControl` nel suo ticket, con un piano approvato dai PM prima di scrivere codice. Nessuna nuova colonna e nessuna nuova schermata decise qui.
* **Ticket coinvolti:** KCK-202; KCK-204, KCK-212
* **Aggiornamento (19/11/2026):** come si risolve la lega e' stato deciso dai PM in D19.

---

## D13 – Operazioni non permesse e comandi riservati

* **Problema:** Il RAD prevede operazioni riservate (all'amministratore della lega, ai partecipanti di una partita, agli iscritti di una partita pubblica) e entry condition che le limitano, ma non dice cosa vede chi non ha il permesso.
* **Decisione:** Regola unica per tutti i casi d'uso: il comando non e' visibile a chi non puo' usarlo (come gia' dice la tabella degli oggetti per DashboardLega: "i comandi riservati agli amministratori"); se la richiesta arriva comunque (es. chiamata diretta), il Control la rifiuta con un messaggio di errore e non modifica nulla. Vale per: voto su partita non Conclusa o da non partecipante (UC_MVP_1), condivisione di partita non pubblica o da non iscritto (UC_SS_1), modifica della lega, generazione dell'invito e gestione membri da parte di un non amministratore (RF_LEG_1..3). La card Codice invito (codice, scadenza, comandi) e' visibile solo all'amministratore. Il controllo lato server resta nelle policy RLS.
* **Ticket coinvolti:** KCK-259, KCK-200, KCK-251, KCK-255, KCK-242, KCK-249, KCK-256, KCK-199, KCK-222, KCK-228; test frame TF_MVP_03, TF_MVP_04, TF_SS_05, TF_SS_06 (KCK-247), TF_LEG_07, TF_LEG_11, TF_LEG_23 (KCK-232)

---

## D14 – Voto MVP: autovoto non ammesso

* **Problema:** UC_MVP_1 mostra "l'elenco dei giocatori partecipanti" (passo 2) ma non dice se il votante puo' votare se stesso.
* **Decisione:** L'autovoto non e' ammesso: il votante non compare nell'elenco dei giocatori votabili. Una richiesta di voto per se stessi viene rifiutata con un messaggio di errore e il voto non e' registrato.
* **Ticket coinvolti:** KCK-259, KCK-200; test frame TF_MVP_07 (KCK-247)

---

## D15 – Classifica: lista vuota e ordine a parita' di titoli

* **Problema:** RF_POS_2 chiede la classifica dei giocatori con piu' titoli MVP e le relative statistiche, ma non dice cosa mostrare se non ci sono titoli ne' come ordinare i pari merito.
* **Decisione:** Senza titoli MVP assegnati la classifica mostra il messaggio "Nessuna classifica disponibile". L'ordine e': titoli MVP vinti, poi voti ricevuti, poi gol, poi assist, poi ordine alfabetico del nome (sono i dati che la tabella degli oggetti attribuisce a ClassificaControl). Gol e assist non inseriti valgono 0 (D2).
* **Ticket coinvolti:** KCK-209, KCK-217; test frame TF_MVP_09, TF_MVP_11 (KCK-247)

---

## D16 – Player Card incompleta, login fallito e recupero password

* **Problema:** UC_ACC_1 non dice cosa succede se la Player Card viene confermata incompleta; RF_ACC_3 e RF_ACC_4 non hanno un caso d'uso e non descrivono gli esiti di errore.
* **Decisione:**
  * Player Card senza ruolo in campo o piede dominante: come UC_ACC_1 E2, errore sul campo, si resta sulla configurazione e la Player Card non viene salvata.
  * Login fallito: lo stesso messaggio generico "Email o password non corretti" per email non registrata e per password errata, cosi' non si rivela quali email sono registrate; campo vuoto: errore sul campo. In ogni caso si resta su FormLogin senza autenticare.
  * Recupero password con email non associata: lo stesso messaggio del caso valido ("Se l'email e' registrata riceverai un messaggio") e nessuna email inviata.
  * Collegamento di recupero scaduto o non valido: messaggio "Collegamento scaduto o non valido", password invariata, si ripete la richiesta di recupero.
  * Nuova password debole nel recupero: stesso controllo e stesso tipo di messaggio di UC_ACC_1 E2; si resta sul modulo.
* **Ticket coinvolti:** KCK-250, KCK-198, KCK-208, KCK-215, KCK-234, KCK-262; test frame TF_ACC_07, TF_ACC_11-13, TF_ACC_16-18 (KCK-232)

---

## D17 – Leghe: nome gia' in uso in modifica, gia' membro, unico amministratore, non membro

* **Problema:** UC_LEG_1 e RF_LEG_1..4 non dicono cosa succede in quattro casi limite.
* **Decisione:**
  * Rinominare la lega con un nome gia' in uso: come UC_LEG_1 E1 (errore, campo evidenziato, si resta su FormLega, nessuna modifica).
  * Codice o link usato da chi e' gia' membro: messaggio "Sei gia' membro della lega \"<nome>\"", con il nome esplicito della lega, nessuna nuova adesione.
  * L'unico amministratore non puo' rimuovere se stesso: il class diagram prevede almeno un amministratore per lega (1..*); la richiesta e' rifiutata con "Nomina un altro amministratore prima di uscire". La cancellazione dell'account resta regolata da D12.
  * Un non membro che apre una lega non vede la DashboardLega: per una lega pubblica vede il comando per unirsi (UC_LEG_1 A1), per una privata il messaggio "Lega privata: serve un invito".
  * Storico degli incontri della DashboardLega (RF_LEG_4): solo le partite Conclusa, dalla piu' recente; le Annullata non si sono giocate e non compaiono ne' nello storico ne' tra le prossime partite (Aperta, Completa, Confermata, in ordine di data). Decisione dei PM su KCK-340.
* **Ticket coinvolti:** KCK-242, KCK-249, KCK-256, KCK-199, KCK-222, KCK-228, KCK-207, KCK-216, KCK-340; test frame TF_LEG_08, TF_LEG_16, TF_LEG_22, TF_LEG_25 (KCK-232)

---

## D18 – Significato di "personalizzare" le notifiche

* **Problema:** RF_NOT_2 permette di "attivare, disattivare o personalizzare le tipologie di notifiche da ricevere", ma il RAD non dice cosa significhi "personalizzare" oltre ad attivare e disattivare.
* **Decisione:** "Personalizzare" significa scegliere, tipologia per tipologia, quali notifiche ricevere: non e' un'operazione diversa da attivare o disattivare una singola tipologia. Le preferenze sono salvate in `Account.preferenzeNotifiche` (D10); una tipologia disattivata non genera notifiche per quell'Account. Nessun altro parametro (canale, orari) senza chiedere ai PM.
* **Ticket coinvolti:** KCK-202, KCK-196 (RF_NOT_2); test frame TF_NOT_02, TF_NOT_05, TF_NOT_06 (KCK-247)

---

## D19 – Lega dell'unico amministratore che cancella l'account

* **Problema:** D12 non blocca la cancellazione dell'unico amministratore di una lega, ma lasciava al ticket di CancellazioneAccountControl la scelta su cosa succede alla lega; il class diagram richiede almeno un amministratore (1..*).
* **Decisione:** Se nella lega restano altri membri, diventa amministratore il membro con piu' presenze confermate nelle partite della lega (Partecipazione con risposta confermata); a parita', il primo in ordine alfabetico di cognome e nome. Se non resta nessun altro membro, la lega viene cancellata. Si calcola con i dati esistenti: nessuna nuova colonna e nessuna modifica al class diagram o alla migration A.
* **Ticket coinvolti:** KCK-204, KCK-212 (CancellazioneAccountControl); test frame TF_SS_11, TF_SS_12 (KCK-247)

---

## D20 – Eta' in registrazione

* **Problema:** UC_ACC_1 chiede l'eta' nel modulo di registrazione (passo 2) ma il RAD non dice se e' obbligatoria ne' se c'e' un'eta' minima.
* **Decisione:** L'eta' e' obbligatoria e deve essere di almeno 14 anni (eta' minima in Italia per dare da soli il consenso ai servizi online, GDPR art. 8; limite superiore 120). Una registrazione senza eta' o con eta' fuori intervallo e' un caso di UC_ACC_1 E2 (dati non validi). Nel database: `account.eta` NOT NULL con CHECK.
* **Ticket coinvolti:** KCK-202, KCK-250, KCK-198; test frame TF_ACC_03 (KCK-232)

---

## D21 – Unicita' del nome della lega

* **Problema:** UC_LEG_1 E1 prevede l'errore "nome lega gia' in uso" ma non dice se due nomi che differiscono solo per maiuscole o spazi sono lo stesso nome.
* **Decisione:** Il nome della lega e' unico senza distinguere maiuscole e spazi iniziali/finali ("Champions Giovedi'" e "champions giovedi' " sono lo stesso nome). Nel database: indice UNIQUE su `lower(btrim(nome))` e CHECK sul nome non vuoto, cosi' il controllo regge anche a due creazioni contemporanee; il Control mostra l'errore di E1. Vale anche per la modifica (D17).
* **Ticket coinvolti:** KCK-202, KCK-242, KCK-249; test frame TF_LEG_04, TF_LEG_05, TF_LEG_08 (KCK-232)

---

## D22 – Messaggi alle entity nei sequence diagram

* **Problema:** I sequence diagram mandano messaggi alle entity (es. `Giocatore.aggiornaDati()` in SD_UC_ACC_1), ma in `class.puml` le entity non hanno metodi e nel codice sono classi di soli dati; l'SDD (§3.2.2, strato Data) affida l'accesso ai dati a un Repository per ogni entity.
* **Decisione:** Ogni messaggio che un sequence manda a un'entity diventa un metodo del **Repository di quella entity**, con lo stesso nome; l'entity resta di soli dati (attributi `final`, `fromJson`/`toJson`). Il Control costruisce l'entity con i nuovi valori e chiama il repository. Messaggi oggi nei sequence:
  * SD_UC_ACC_1: `Account.create(dati)`, `Giocatore.create()`, `Giocatore.aggiornaDati()` → `AccountRepository` (Giocatore e GestoreCampo stanno in AccountRepository);
  * SD_UC_PAR_1: `Campo.getDisponibilita()`, `Campo.getTariffa()` → `CampoRepository`; `Partita.create(stato=Aperta)` → `PartitaRepository`; `Prenotazione.create()` → `PrenotazioneRepository`;
  * SD_UC_PAG_1: `Quota.leggiQuota()`, `Quota.registraVersamento()` → `QuotaRepository`; `Transazione.creaTransazione()` → `TransazioneRepository`.

  Il messaggio di creazione `create` diventa il metodo di inserimento del repository; quando nello stesso repository sarebbe ambiguo (AccountRepository crea sia Account sia Giocatore), il nome si propone nel piano del ticket e si fa approvare.
* **Aggiornamento (24/11/2026, KCK-229):** la scrittura delle Transazioni non passa da `TransazioneRepository`, che resta di sola lettura: per DG1 e DG2 (SDD v1.4) e per la RLS di KCK-233 il client non puo' inserire ne' modificare `transazione`. `Transazione.creaTransazione()` di SD_UC_PAG_1 la realizza il server: la Edge Function dei pagamenti (KCK-225) e il webhook di Stripe (KCK-231), chiamati dal Control tramite `GatewayPagamenti` (D26, C21).
* **Ticket coinvolti:** KCK-196, KCK-203, KCK-211 (repository); KCK-250, KCK-235, KCK-214 (Control che chiamano questi metodi); KCK-246, KCK-252 (entity)

---

## D23 – Chi genera l'id degli oggetti nuovi

* **Problema:** Nelle entity `id` e' obbligatorio e `toJson` lo scrive, ma nelle migration l'id lo genera il database (`DEFAULT gen_random_uuid()`); va deciso chi lo genera per un oggetto nuovo.
* **Decisione:** L'id lo genera **il database**. Il repository inserisce la riga senza `id`, si fa restituire la riga creata e costruisce l'entity con l'id vero; nelle entity `id` resta obbligatorio (un'entity rappresenta sempre un oggetto salvato) e `toJson` lo scrive per gli aggiornamenti. Nessuna dipendenza nuova per generare uuid nel client. Per Account l'id e' quello di Supabase Auth, scritto dal trigger della migration A. Per la Lega la creazione e' un'unica chiamata (lega, membro e amministratore nella stessa transazione, vedi PR #38) che restituisce l'id.
* **Ticket coinvolti:** KCK-196, KCK-203, KCK-211 (repository); KCK-242 (creazione lega); KCK-246, KCK-252 (entity)

---

## D24 – Valori e vincoli dello schema B (campo, partita, prenotazione, partecipazione)

* **Problema:** RAD e class diagram non elencano i valori di `statoBlocco` e `rispostaStato`, e la regola 4 di `class_diagram_sdd.md` (UNIQUE su campo e intervallo) non impediva slot sovrapposti ma non identici, che il ticket KCK-210 vieta.
* **Decisione:** `Prenotazione.statoBlocco` = `bloccato`, `confermato`, `liberato`; lo slot e' "attivo" quando e' bloccato o confermato, e uno slot bloccato ha sempre `scadenzaBlocco`. `Partecipazione.rispostaStato` = `confermata`, `ritirata`. Gli slot attivi di uno stesso campo non possono sovrapporsi: vincolo di esclusione (`EXCLUDE USING gist`, estensione `btree_gist`) al posto dell'UNIQUE, con intervalli semiaperti (18:00/19:00 e 19:00/20:00 sono ammessi). `Partita.stato` ammette i 5 stati dello statechart (compreso `Confermata`). Una partita pubblica non ha lega (associazione 10): CHECK nel database. D7 si ripete come CHECK (almeno 2 giocatori per lato della tipologia, es. 10 per il 5v5) come seconda difesa: messaggio all'utente, data nel passato, limite di 24 ore (D5) e `gestisciAnnullamento()` (D6) restano nel Control. Importi di `Prenotazione` in `numeric(10,2)`. La FK dell'organizzatore e' `partita.giocatore_id` (regola 9).
* **Cancellazione dei dati (DG4):** le chiavi esterne verso Giocatore, GestoreCampo, Lega, Campo e Partita sono `ON DELETE CASCADE` (D12: la cancellazione dell'account non si blocca mai). Cancellando un organizzatore spariscono le sue partite con prenotazioni e partecipazioni, anche quelle concluse con le statistiche di altri giocatori (DG5): se `CancellazioneAccountControl` deve riassegnarle e' una scelta da fare in KCK-204.
* **Ticket coinvolti:** KCK-210 (migration B, PR #51); KCK-203 (repository B); KCK-252 (entity Partita, Prenotazione, Partecipazione); KCK-204 (cancellazione account)
* **Aggiornamento (23/11/2026, KCK-226):** oltre al Control, i passaggi di stato della partita e il limite di 24 ore per l'annullamento (D5) sono garantiti anche nel database dal trigger `partita_cambio_stato_consentito` (funzione `verifica_cambio_stato_partita()`): dal client e' ammesso solo l'annullamento da parte dell'organizzatore, da Aperta, Completa o Confermata e a piu' di 24 ore da `data_ora`; gli altri passaggi li fa il server. Il messaggio all'utente resta nel Control.

---

## D25 – Quote: chi le crea, importo, commissione e termine di versamento

* **Problema:** Nessun caso d'uso o sequence dice chi crea la Quota e quando, se l'Organizzatore e' un partecipante, come si calcola la quota (UC_PAR_1 passo 3), quanto vale la commissione (RF_PAG_2) e qual e' il termine di versamento (`Quota.termineVersamento`, statechart: scadenza pagamento). Righe C9–C13 di `CONTROLLO_COERENZA.md` (KCK-221).
* **Decisione:**
  * **Organizzatore (C10):** alla creazione della partita viene creata anche la sua Partecipazione con `rispostaStato` = `confermata`: occupa un posto (RF_PAR_2) e versa la quota come gli altri.
  * **Formula (C11):** `costoConcordato` = `Campo.tariffaOraria` × durata in ore di `Prenotazione.intervallo`; `quotaIndividuale` = `costoConcordato` / `Partita.numPartecipantiRichiesti`, arrotondata per eccesso al centesimo; `nettoGestore` = `costoConcordato` − `commissione`.
  * **Commissione (C12):** 5% di `costoConcordato`, arrotondata al centesimo, salvata in `Prenotazione.commissione`; il 5% e' una costante di configurazione definita in un solo punto. Pagamenti solo in modalita' test di Stripe.
  * **Creazione della Quota (C9):** quando la partita passa a Completa, GestionePartitaControl chiede a GestioneTransazioniControl (dipendenza ammessa Partite -> Pagamenti) di creare, tramite QuotaRepository, una Quota per ogni Partecipazione `confermata` che non ne ha gia' una, con `importo` = `quotaIndividuale` e `statoVersamento` = `da_versare`. Valori di `statoVersamento`: `da_versare`, `versata`, `rimborsata`. Se un Giocatore si ritira e la partita torna Aperta, la sua Quota `da_versare` si elimina; se e' `versata` si rimborsa con il flusso di RF_PAG_3.
  * **Termine (C13):** `termineVersamento` = 24 ore prima di `Partita.dataOra` (come D5); se la partita diventa Completa quando mancano gia' meno di 24 ore, 2 ore prima di `dataOra`. Allo scadere con quote `da_versare` il server annulla la partita con il flusso di D6. Il termine e' della singola Quota: basta una quota `da_versare` con `termineVersamento` passato perche' una partita Completa venga annullata; la condizione sullo stato Completa rende l'annullamento idempotente (KCK-361). La Checkout Session non ha una scadenza propria (`expires_at`): una sessione aperta prima del termine e pagata dopo porta la Quota a `versata` su una partita gia' Annullata, e quella quota la rimborsa il giro successivo del job di D6.
* **Ticket coinvolti:** KCK-218 (migration C, CHECK su `statoVersamento`); KCK-211 (repository C); KCK-235 (creazione partita e Partecipazione dell'Organizzatore); KCK-214 (pagamento); KCK-197 (annullamento e rimborsi); KCK-252 (entity Quota, Prenotazione); KCK-361 (annullamento per scadenza)

---

## D26 – Conferma della partita e chiamate tra sottosistemi

* **Problema:** In SD_UC_PAG_1 la conferma della prenotazione e' un'auto-chiamata di GestioneTransazioniControl, mentre `component.puml` ammette solo Partite -> Pagamenti; in SD_UC_PAR_1 i Control delle Partite leggono il Campo, che sta nel sottosistema Strutture; i messaggi a GatewayPagamenti non hanno operazioni e la notifica di conferma agli altri Giocatori non compare nel sequence. Righe C14, C16, C20, C21 di `CONTROLLO_COERENZA.md` (KCK-221).
* **Decisione:**
  * **Conferma (C14, C15):** GestioneTransazioniControl, tramite QuotaRepository, conta le quote `da_versare` e verifica "tutte le quote versate". Dopo l'ultimo `registraVersamento()` lo rileva il server (trigger o Edge Function, come in D6), che esegue il flusso di `confermaPrenotazione()` di GestionePartitaControl (C4): partita Confermata, slot `confermato` tramite PrenotazioneControl, accredito al Gestore chiesto a GestioneTransazioniControl (`disponiAccredito()`). Non si aggiunge la dipendenza Pagamenti -> Partite.
    * Realizzazione (KCK-379, decisione dei PM sul Bug di TC_5.2_4): il trigger `conferma_partita_dopo_ultimo_versamento` (KCK-317), nella transazione in cui porta la partita da Completa a Confermata, scrive le notifiche `partita_confermata` (messaggio «La partita è confermata.», UC_PAG_1 passo 8) per i destinatari di C20 e mette in coda con pg_net la chiamata all'azione `disponi_accredito` della Edge Function `pagamenti` (`prenotazione_id`), con URL e chiave service role letti dai segreti Vault `kickly_url_funzioni` e `kickly_chiave_service_role`, come il job di KCK-361. La messa in coda sta in un blocco `BEGIN ... EXCEPTION`: qualsiasi errore, segreti mancanti compresi, diventa un `WARNING` senza segreti nel messaggio e non fa mai fallire la conferma ne' il webhook. `disponi_accredito` richiede la partita Confermata (l'accredito segue la conferma; codice `partita_non_confermata`) e, con la chiave service role, non controlla l'attore; restano gli altri controlli (quote versate, Gestore collegato, accredito gia' disposto, chiave di idempotenza Stripe). Fuori dal Bug (secondo blocco): nuovo tentativo con pg_cron se la richiesta fallisce, completamento dell'accredito al collegamento del Gestore (D3), notifiche push FCM.
    * Allo stesso modo, nell'annullamento per scadenza (KCK-361, D6) il passaggio ad Annullata e la liberazione dello slot li fa la funzione SQL server-side `annulla_partite_per_scadenza()`, chiamata dalla Edge Function `pagamenti`, come il trigger di conferma di KCK-317: Pagamenti non chiama i Control delle Partite.
  * **Campo (C16):** PrenotazioneControl e GestionePartitaControl chiedono disponibilita' e tariffa a GestioneCampiControl (dipendenza ammessa Partite -> Strutture), che usa `CampoRepository` con i metodi di D22. `component.puml` non cambia.
    * Elenco dei campi (UC_PAR_1 passo 2, decisione dei PM su KCK-340): D22 non prevedeva un modo per elencarli e l'Organizzatore deve sceglierne uno. Si aggiungono `CampoRepository.findAll()` (tutti i campi, per nome; la policy RLS `campo_select_authenticated` lo consente gia', nessuna migration) e `GestioneCampiControl.visualizzaCampi()`, che la GUI di creazione partita usa per caricare la lista passata a `FormCreazionePartita`.
    * Quota del Giocatore per la partita (UC_PAG_1 passo 1, decisione dei PM): D22/seq_pagamento_quota partono da una quota gia' nota, ma la GUI della partita deve ricavarne l'id. Si aggiungono `QuotaRepository.findByGiocatoreEPartita()` (join sulla partecipazione, solo lettura; la RLS `quota_select_own` lo consente gia', nessuna migration) e `GestioneTransazioniControl.leggiQuotaGiocatore()`, usato per aprire `/pagamento/:quotaId/:partitaId`.
    * Esito al rientro dalla Checkout (Bug KCK-371, TC_5.1_5): `GestioneTransazioniControl.richiediRiepilogo()` riceve il parametro facoltativo `verificaEsito` e restituisce anche `ultimoPagamentoFallito`. Con `verificaEsito` e quota `da_versare` legge le transazioni della quota con `TransazioneRepository.findByQuota()` (metodo esistente, solo lettura; la RLS `transazione_select_own_quota` lo consente gia', nessuna migration): se tutti i pagamenti sono `fallita` (D27) InterfacciaPagamento mostra UI_PAG_4 con mancato addebito e nuovo tentativo (UC_PAG_1 E1); con un pagamento ancora `in_attesa` resta l'invito a verificare l'esito (E2). Nel sequence e' una lettura di Transazione in piu' dopo `leggiQuota()`; il RAD non cambia.
  * **Voto MVP in UI_PAR_4 (decisione dei PM su KCK-320):** si aggiunge il metodo di sola lettura `GestionePartecipazioneControl.haPartecipazioneConfermata(partitaId, giocatoreId)` per verificare se l'utente autenticato ha una Partecipazione con risposta `confermata` alla partita. In DettaglioPartita il comando «Vota l'MVP» e' disponibile solo se la partita e' `Conclusa` e il metodo conferma la partecipazione.
  * **Notifiche (C20):** alla conferma NotificaControl notifica tutti i Giocatori con Partecipazione `confermata` e il Gestore del Campo (estende C7).
  * **GatewayPagamenti (C21):** e' un'interfaccia del livello Data con `richiediPagamento()` e `disponiAccredito()`, piu' `disponiRimborso(partitaId): EsitoRimborso` (quote rimborsate e totale) per il rimborso di RF_PAG_3, aggiunto con KCK-323 e chiamato da `GestioneTransazioniControl.rimborsaQuote()`; `completaPagamento()` lo fa il Giocatore sulla pagina del fornitore e non e' un metodo.
* **Ticket coinvolti:** KCK-214 (pagamento e conferma); KCK-235 (creazione partita); KCK-197 (annullamento); KCK-224, KCK-243 (notifiche); KCK-211 (repository C); KCK-320 (voto MVP da UI_PAR_4); KCK-340 (elenco dei campi); KCK-362 (quota del Giocatore per la partita); KCK-361 (annullamento per scadenza); KCK-379 (accredito e notifiche alla conferma)

---

## D27 – Valori e vincoli dello schema C (votazione MVP, notifica, quota, transazione)

* **Problema:** RAD e class diagram non elencano i valori di `VotazioneMVP.statoVotazione`, `Notifica.tipo` e `Transazione.stato`; la regola 2 di `class_diagram_sdd.md` chiede un CHECK sui valori ammessi (KCK-218).
* **Decisione:** `statoVotazione` = `aperta` (si apre quando la partita passa a Conclusa, D1), `chiusa` (alla scadenza o a voti completati, con `vincitore` assegnato). `Notifica.tipo` = `apertura_sondaggio_mvp`, `apertura_convocazioni` (RF_NOT_1) e `partita_confermata` (D26, C20); un nuovo tipo si aggiunge con una migration quando un ticket lo richiede. `Transazione.stato` = `in_attesa`, `completata`, `fallita`. `Quota.statoVersamento` resta come in D25. Le tabelle si chiamano `votazione_mvp`, `preferenza_voto_mvp` (la mappa `preferenzeVotanteVotato`, chiave primaria (votazione, votante) e CHECK contro l'autovoto come seconda difesa di D14), `notifica`, `quota`, `transazione`; al massimo un pagamento non fallito per Quota (indice univoco parziale, DG2): un pagamento `fallita` non ha addebitato nulla e il Giocatore puo' riprovare.
* **Ticket coinvolti:** KCK-218 (migration C); KCK-211 (repository C); KCK-252 (entity VotazioneMVP, Notifica, Quota, Transazione)

---

## D28 – Registrazione, ripresa dell'onboarding e regola della password

* **Problema:** Il piano di KCK-250 ha trovato punti non coperti. `AccountRepository` non ha un'operazione per creare le credenziali (registrazione con password) ne' per salvare il ruolo definitivo lasciando la Player Card incompleta; il RAD non dice con quale operazione si riprende l'onboarding interrotto (UC_ACC_1 E3); UC_ACC_1 E2 parla di "password debole" senza dire quando una password e' debole.
* **Decisione:**
  * **Credenziali:** `AccountRepository.registra(email, password, nome, cognome, eta)` crea l'utente nel servizio di autenticazione, con nome, cognome ed eta' nei metadati, e restituisce l'id dell'account: la riga `account` la crea il trigger della Migration A (C6). Se l'email e' gia' registrata (UC_ACC_1 E1) lancia un'`AppException` con codice `email_gia_registrata`, come `credenziali_non_valide` per il login. La password passa solo al servizio di autenticazione e non si salva (`class_diagram_sdd.md` §3, regola 2).
  * **Ruolo definitivo (passo 7):** `AccountRepository.salvaRuolo(accountId, ruolo)` imposta `ruolo_account` e crea la riga `giocatore` con la Player Card vuota (C6: il Giocatore nasce alla scelta del ruolo). `completaOnboardingGiocatore` resta l'operazione che salva la Player Card e porta `statoOnboarding` a `completato`.
  * **Ripresa dell'onboarding (E3):** `RegistrazioneControl.passoOnboardingDaRiprendere(Account)` restituisce `sceltaRuolo` se l'account non ha ancora un ruolo, `playerCard` se e' un Giocatore senza ruolo in campo o piede dominante, `nessuno` se `statoOnboarding` e' `completato`. Il ramo del Gestore del Campo (configurazione della struttura) e' definito dai ticket KCK-223 e KCK-227. Dopo `AutenticazioneControl.login()` la GUI chiama il metodo sull'`Account` restituito.
  * **Password debole (E2):** una password e' valida se ha almeno 8 caratteri, con almeno una maiuscola e un numero (formato `^(?=.*[A-Z])(?=.*\d).{8,}$` del Test Plan, C12_TP §11.1). Altrimenti `PasswordDeboleException` con messaggio "La password deve avere almeno 8 caratteri, una maiuscola e un numero". La regola sta in una sola funzione del Domain, usata da `RegistrazioneControl` e da `RecuperoPasswordControl` (D16). *Aggiornata il 2/12 (KCK-360): la prima versione di D28 chiedeva "una lettera"; il Test Plan, la TCS (TC_1.2_5) e il mock-up UI_2 chiedono la maiuscola e hanno la precedenza, perche' D28 era stata decisa prima che il Test Plan esistesse.* Il minimo di 6 caratteri di `supabase/config.toml` resta come difesa del servizio.
  * **Chi li scrive:** i due metodi di `AccountRepository` li aggiunge l'autore di KCK-250 nella sua PR (interfaccia, implementazione Supabase e in memoria, test), con Pietro Senatore come revisore: e' un'eccezione alla regola sui repository di altri, decisa dai PM per non fermare lo sprint.
* **Ticket coinvolti:** KCK-250 (registrazione Giocatore e Player Card); KCK-198 (schermate); KCK-234, KCK-262 (recupero password); KCK-223, KCK-227 (ramo Gestore); test frame TF_ACC_01, TF_ACC_04, TF_ACC_18 (KCK-232)

---

## D29 – Formato e durata del codice d'invito della lega

* **Problema:** UC_LEG_1 passo 4 chiede di generare "un codice d'invito univoco" alla creazione della lega e la tabella degli oggetti dice che `Lega` contiene il codice e la sua scadenza, ma il RAD non dice ne' il formato ne' la durata; nel database codice e scadenza sono obbligatori insieme (CHECK `lega_codice_invito_scadenza_check`).
* **Decisione:** Il codice ha 8 caratteri scelti tra lettere maiuscole e cifre, senza quelli facili da confondere (0/O, 1/I), generati con `Random.secure()` di `dart:math` (nessuna dipendenza nuova). La scadenza e' di 7 giorni dalla creazione. Lo genera `GestioneLegaControl`; se il database rifiuta il codice perche' gia' usato, il Control ne genera un altro.
* **Ticket coinvolti:** KCK-242 (creazione lega); KCK-256 (generazione e condivisione dell'invito, adesione)

---

## D30 – Dashboard del Gestore, orari liberi alla creazione e creazione atomica della partita

* **Problema:** Le prove manuali del 3/12 hanno mostrato tre lacune. (1) Il Gestore del Campo (RF_ACC_1, RF_PAG_2, percorso NP_GES, mock-up UI_GES_1..4) dopo l'accesso vedeva la dashboard del Giocatore: la Boundary `DashboardGestore` non era stata realizzata. (2) In UC_PAR_1 il Giocatore scopriva che uno slot era occupato solo dopo l'invio (flusso alternativo "SlotNonDisponibile"), senza vedere subito gli orari liberi. (3) Creare una partita richiede due scritture legate (partita e prenotazione dello slot): con due chiamate separate un errore a meta' lascia una partita senza prenotazione, e la riga `prenotazione` non era leggibile agli altri partecipanti.
* **Decisione:**
  * **DashboardGestore** (Boundary di Pagamenti/Strutture, tabella degli oggetti del RAD) e' una sola classe con quattro schermate, come `Dashboard` per il Giocatore: Home (UI_GES_2), elenco campi (UI_GES_1), modulo del campo (UI_GES_3), Prenotazioni e accrediti (UI_GES_4). Ha una shell propria (Home, Campi, Prenotazioni, Profilo) e rotte `/gestore...`; dopo l'onboarding il router manda il Gestore a `/gestore` e rimanda al `/dashboard` chi non e' Gestore. `PassoOnboarding` non cambia.
  * **Control del Gestore:** `GestioneCampiControl.visualizzaCampiGestore(gestoreId)` e `salvaCampo(...)` (crea o modifica un campo con controllo del proprietario e dei dati: `DatiCampoNonValidiException`, `CampoNonDelGestoreException`); `componiOrariDisponibilita` / `interpretaOrariDisponibilita` traducono la fascia (giorno iniziale e finale, apertura e chiusura) nel testo di `Campo.orariDisponibilita` gia' usato da `PrenotazioneControl`. `GestioneTransazioniControl.avviaCollegamentoAccount()` (D3: azione `onboarding_gestore` della Edge Function `pagamenti`, tramite il nuovo metodo `GatewayPagamenti.avviaCollegamentoAccount`) e `riepilogoAccrediti(gestoreCampoId)` (movimenti e totali "accreditato" e "in attesa").
  * **Prenotazioni del Gestore (UI_GES_2 "Prossime prenotazioni", UI_GES_4 "Prenotazioni e accrediti"):** `GestionePartitaControl.visualizzaPrenotazioniGestore(gestoreCampoId)` legge i campi del Gestore da `GestioneCampiControl.visualizzaCampiGestore` (Partite -> Strutture, ammesso da `component.puml`) e per ciascuno le prenotazioni con `PrenotazioneRepository.findByCampo` (nessun metodo nuovo nel repository); restituisce campo, prenotazione e inizio/fine dello slot ricavati da `Prenotazione.intervallo`. La Boundary abbina ogni prenotazione al proprio accredito tramite `Transazione.prenotazioneId` (da `riepilogoAccrediti`): `ACCREDITATO` (accredito completato), `IN ATTESA` (quote in corso o accredito non ancora disposto, importo = `nettoGestore`), `ANNULLATA` (slot `liberato`, 0 euro). Nella Home l'indicatore "oggi" conta le prenotazioni `confermato` di oggi. Nessuna policy RLS nuova: il Gestore legge gia' le prenotazioni dei propri campi.
  * **Orari liberi (UC_PAR_1):** `PrenotazioneControl.slotLiberi(campoId, giorno)` elenca gli orari liberi del giorno con la stessa regola usata per le alternative dell'errore (`_slotAlternativi`); `GestionePartitaControl.visualizzaSlotLiberi` lo espone alla GUI e `numMinimoPartecipanti(tipologia)` ricava il minimo dalla tipologia (due squadre, D7). `FormCreazionePartita` mostra gli orari appena scelti campo e giorno.
  * **Creazione atomica:** funzione SQL `crea_partita(...)` (SECURITY INVOKER, quindi valgono le RLS dell'utente) che inserisce partita e prenotazione nella stessa transazione; un conflitto di slot (vincolo di esclusione, codice 23P01) annulla anche la partita. Policy `prenotazione_select_partita_visibile`: la prenotazione e' leggibile da chi vede la partita. Migration `20261203120000_crea_partita_e_lettura_prenotazioni.sql`; `SupabasePrenotazioneRepository` la chiama via RPC (`crea_partita`, `get_slot_occupati`).
  * **Scarti rispetto al mock-up** (il modello prevale, regola di AGENTS.md): la commissione non e' mostrata come percentuale fissa (il mock-up UI_GES_3 riporta l'8%, D25/trigger usano il 5%); non esiste l'entity "struttura" (i campi appartengono direttamente al Gestore); non ci sono "formati ammessi" ne' piu' fasce orarie per campo; l'indicatore "slot liberi nelle prossime 48 ore" non e' previsto dal RAD; nelle righe delle prenotazioni mancano il formato della partita ("calcetto 5vs5") e le quote versate ("7 quote su 14"): partita e quote sono dei giocatori e le RLS non le mostrano al Gestore, e il RAD non prevede una lettura dedicata. Aggiungerle richiederebbe una policy o una funzione SQL nuova, da decidere con i PM (la prenotazione `bloccato` si presenta come "QUOTE IN CORSO" senza il conteggio).
  * **Rimborso:** un errore tecnico durante il rimborso dell'annullamento non e' piu' mostrato come errore tecnico: `GestionePartitaControl.gestisciAnnullamento` lo converte in `RimborsoNonRiuscitoException`.
* **Ticket coinvolti:** KCK-223, KCK-227 (ramo Gestore, D3, D28); KCK-310 (annullamento e rimborso)
* **Aggiornamento (07/12/2026, KCK-395):** lo scarto sui "formati ammessi" e' superato da D33: il Campo ha ora una sola `tipologia` (formato di gioco). Resta valido che un campo ha una sola fascia oraria.

---

## D31 – Ricerca delle leghe pubbliche e accesso diretto (UC_LEG_1 A1)

* **Problema:** UC_LEG_1 A1 dice che una lega pubblica e' "visibile nella ricerca globale" e consente "l'accesso diretto anche senza codice", ma il RAD non dice dove si cerca, con che etichetta ne' cosa succede quando si sceglie una lega. Il mock-up UI_LEG_1 mostra solo il link "Esplora le leghe pubbliche" e non c'e' un mock-up per l'elenco dei risultati. Il test TC_2.1_6 (KCK-331) cerca il testo "Cerca leghe pubbliche".
* **Decisione dei PM (KCK-372):**
  * La ricerca sta in `VistaLeghe` (tabella degli oggetti del RAD: "permette la ricerca delle leghe pubbliche"), senza una nuova classe. Il link si chiama "Cerca leghe pubbliche", come nel test TC_2.1_6, e **non** "Esplora le leghe pubbliche" del mock-up UI_LEG_1: e' uno scarto dichiarato dal mock-up, che e' un PNG e non si modifica. Il link sta sotto i pulsanti "Crea lega" e "Unisciti", sopra l'elenco delle proprie leghe, e non sotto l'elenco come nel mock-up: con molte leghe in fondo all'elenco non sarebbe visibile.
  * Aperta la ricerca, la sezione mostra un campo "Cerca per nome" e l'elenco delle leghe pubbliche ordinato per nome (filtro senza distinguere maiuscole e minuscole). Il tasto indietro torna alle proprie leghe.
  * Toccare una lega pubblica fa entrare subito il Giocatore, senza codice d'invito e senza schermata di conferma (A1, e RNF_U_2: al massimo 3 interazioni), e apre la `DashboardLega`. Chi e' gia' membro non viene iscritto di nuovo (D17): gli si apre solo la dashboard.
  * `GestioneAdesioneControl.cercaLeghePubbliche({testo})` legge le leghe con `LegaRepository.findPubbliche()` e le filtra e ordina nel Control; l'ingresso usa il metodo gia' esistente `accediDirettamente`. Nessun metodo nuovo nel repository e nessuna migration: le policy RLS `lega_select_pubblica_o_membro` e `membro_lega_insert_se_stesso_pubblica` lo consentono gia'.
* **Ticket coinvolti:** KCK-372 (bug TC_2.1_6); KCK-331 (test di sistema RF_LEG_1)

---

## D32 – Rigenerazione del codice d'invito nella DashboardLega

* **Problema:** Il mock-up UI_LEG_3 mostra nella card Codice invito «Condividi link» e «Copia codice», ma non un comando per sostituire un invito gia' condiviso.
* **Decisione dei PM (KCK-377):** Nella card Codice invito della `DashboardLega` e' presente anche il pulsante «Rigenera codice» sotto «Condividi link» e «Copia codice»: e' uno scarto dichiarato dal mock-up UI_LEG_3. La rigenerazione usa `GestioneLegaControl.rigeneraCodiceInvito(idLega, idGiocatore)`, con controllo dei permessi riservato all'amministratore; genera secondo D29 (8 caratteri con `Random.secure()`, con retry su collisione) e salva tramite `LegaRepository.updateLega`. Il nuovo codice sostituisce immediatamente il precedente, invalidando il codice precedente e i link gia' inviati; il loro uso restituisce l'errore E2 di UC_LEG_1, «Codice d'invito errato o scaduto». La scadenza riparte da sette giorni dalla rigenerazione, come in D29.

---

## D33 – Tipologia del Campo (formato di gioco)

* **Problema:** Il mock-up UI_GES_3 ha la sezione "FORMATI AMMESSI" (5vs5, 7vs7, 11vs11) e UI_GES_1 mostra il formato di ogni campo ("Calcio a 7 · € 80,00/ora"), ma `Campo` aveva solo nome, ubicazione, tariffaOraria e orariDisponibilita e D30 escludeva i "formati ammessi". I due mock-up non concordano: UI_GES_3 parla di piu' formati, UI_GES_1 ne mostra uno per campo.
* **Decisione dei PM (KCK-395):**
  * Il "tipo di campo" e' **solo il formato di gioco**; superficie e copertura (es. "sintetico coperto") non sono previste.
  * Un solo valore per campo: attributo `Campo.tipologia: String [0..1]` (class diagram), colonna `campo.tipologia` con CHECK `campo_tipologia_check` sugli stessi valori di `Partita.tipologia` (`5v5` ... `11v11`, regola 1 di `class_diagram_sdd.md`). Supera la riga di D30 sui "formati ammessi" (vedi l'aggiornamento di D30).
  * **Obbligatorieta':** facoltativa nel database e nell'entity (i campi creati prima di KCK-395, il seed e i test pgTAP restano `NULL`, mostrati in UI_GES_1 come "Tipo da definire"); obbligatoria in `GestioneCampiControl.salvaCampo`, che lancia `DatiCampoNonValidiException` (campo `tipologia`) se manca o non e' ammessa. Migration `20261207120000_kck_395_tipologia_campo.sql`; nessuna policy RLS nuova.
  * **Valori in Strutture:** `Campo` e `GestioneCampiControl` non importano `TipologiaPartita` (la dipendenza Strutture -> Partite non e' ammessa da `component.puml`): i 7 valori sono ripetuti nella costante `GestioneCampiControl.tipologieCampo`.
  * **Valori ripetuti:** i valori ammessi stanno in tre CHECK (`lega_tipologia_match_check`, `partita_tipologia_check`, `campo_tipologia_check`) e in due costanti Dart (`TipologiaPartita.valori` e `GestioneCampiControl.tipologieCampo`): se si aggiunge un formato, vanno aggiornati tutti insieme.
  * **Scarti rispetto al mock-up** (il modello prevale): la sezione di UI_GES_3 si chiama "Tipo di campo", a scelta singola, con 7 chip invece di 3; l'etichetta e' "5vs5" come nel mock-up (il valore si converte come in `FormCreazionePartita`, che pero' mostra "5 vs 5"); il formato compare in UI_GES_1 (elenco campi) e nella sezione "I TUOI CAMPI" della Home (UI_GES_2) come "7vs7", non come "Calcio a 7" / "Calcetto 5vs5".
* **Decisione (KCK-401, RF_PAR_1):** la creazione propone solo i campi con `campo.tipologia` identica a `partita.tipologia` (compatibilita' esatta); i campi con `tipologia IS NULL` sono esclusi perche' il formato non e' noto. Il client filtra il dropdown e azzera campo, orario e slot disponibili se la tipologia cambia e il campo scelto non e' piu' compatibile. Il Control ripete la validazione nel riepilogo e alla conferma; Supabase la garantisce nella RPC `crea_partita` e nel trigger di coerenza sulle prenotazioni.
* **Ticket coinvolti:** KCK-395, KCK-401
