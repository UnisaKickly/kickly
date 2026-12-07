<!--
  Manuale d'uso di Kickly (KCK-96).
  Percorsi screenshot relativi a docs/assets/manuale/.
-->

# Manuale d'uso — Kickly

| | |
|---|---|
| **Progetto** | Kickly |
| **Riferimento** | C12_RAD · KCK-96 |
| **Versione** | 1.0 |
| **Data** | 07/12/2026 |
| **Autori** | Antonio Tolino |
| **Revisori** | Mario Celzo, Renato Mancino |
| **Stato** | In revisione |

## Revision History

| Data | Versione | Descrizione | Autori |
|---|---|---|---|
| 30/11/2026 | 0.1 | Creazione struttura iniziale dal template di progetto | Antonio Tolino |
| 07/12/2026 | 1.0 | Stesura completa del manuale d'uso per Giocatori e Gestori del Campo, pagamenti test Stripe, privacy, FAQ, scenario guidato e riferimenti screenshot | Antonio Tolino |

## Indice

1. [Introduzione](#1-introduzione)
2. [Accesso alla piattaforma (Web e Android)](#2-accesso-alla-piattaforma-web-e-android)
3. [Registrazione, Onboarding e Player Card](#3-registrazione-onboarding-e-player-card)
4. [Leghe e Inviti](#4-leghe-e-inviti)
5. [Partite e Gestione delle Presenze (RSVP)](#5-partite-e-gestione-delle-presenze-rsvp)
6. [Pagamenti e Rimborsi (Modalità Test)](#6-pagamenti-e-rimborsi-modalità-test)
7. [Voto MVP, Classifica e Notifiche](#7-voto-mvp-classifica-e-notifiche)
8. [Rete Sociale, Sicurezza degli Accessi e Privacy](#8-rete-sociale-sicurezza-degli-accessi-e-privacy)
9. [Guida per il Gestore del Campo](#9-guida-per-il-gestore-del-campo)
10. [Scenario guidato completo: la prima partita di Marco](#10-scenario-guidato-completo-la-prima-partita-di-marco)
11. [Domande Frequenti (FAQ)](#11-domande-frequenti-faq)
12. [Risoluzione dei problemi](#12-risoluzione-dei-problemi)

---

## 1. Introduzione

### 1.1 Scopo del documento

Questo manuale guida passo dopo passo gli utenti finali nell'utilizzo quotidiano di **Kickly**, l'applicazione pensata per organizzare partite di calcio amatoriale (dal 5vs5 all'11vs11), coordinare le presenze dei partecipanti, dividere e versare le quote del campo in modo digitale ed eleggere il miglior giocatore a fine gara.

Il documento descrive esclusivamente ciò che l'utente vede a schermo e le azioni che può compiere sull'applicazione reale, senza richiedere competenze informatiche.

### 1.2 Cos'è Kickly e chi può usarlo

**Kickly** è un'applicazione sviluppata come progetto universitario presso l'Università degli Studi di Salerno (Corso di Ingegneria del Software). La piattaforma mette in contatto tre profili d'uso principali:

1. **Giocatore:** crea il proprio profilo sportivo (*Player Card*), si unisce a leghe esistenti o ne crea di nuove, conferma la propria presenza alle partite, versa la propria quota del campo e vota il migliore in campo a fine partita.
2. **Organizzatore (Giocatore che crea una partita):** è un Giocatore che pianifica un incontro scegliendo struttura sportiva, data, fascia oraria, formato e visibilità (partita pubblica o riservata a una lega). Può condividere l'invito alla partita ed eventualmente annullarla entro i termini consentiti.
3. **Gestore del Campo:** è il responsabile di una struttura sportiva che registra i propri campi da gioco, imposta tariffe orarie e orari di apertura, riceve le prenotazioni generate dalle partite e incassa i relativi importi tramite piattaforma di pagamento.

> **Nota sulla scelta del ruolo:** il ruolo (**Giocatore** oppure **Gestore del Campo**) viene scelto durante la registrazione iniziale ed è definitivo per quell'account. Se una stessa persona desidera sia giocare sia gestire un impianto sportivo, deve registrare due account con indirizzi email distinti.

### 1.3 Definizioni, acronimi e abbreviazioni

| Termine | Significato nel manuale |
|---|---|
| **APK** | *Android Package Kit*: il file di installazione dell'applicazione Kickly per smartphone e tablet Android. |
| **MVP** | *Most Valuable Player*: il miglior giocatore della partita, votato dai partecipanti al termine dell'incontro. |
| **Player Card** | La scheda sportiva del Giocatore, che riporta ruolo preferito in campo, piede dominante, disponibilità e statistiche (partite giocate, gol, assist e premi MVP). |
| **RSVP** | Dal francese *Répondez s'il vous plaît* ("Si prega di rispondere"): la risposta con cui un giocatore conferma o declina la propria presenza a una partita. |
| **Stripe** | Il servizio esterno utilizzato da Kickly per gestire in sicurezza i pagamenti con carta e gli accrediti ai gestori. Nella versione dimostrativa opera esclusivamente in **modalità test** (nessun addebito reale). |
| **RF / UC** | Codici identificativi dei **Requisiti Funzionali** (*RF*) e dei **Casi d'Uso** (*UC*) definiti nel Documento di Analisi dei Requisiti (*C12_RAD*), riportati all'inizio di ogni sezione per tracciabilità. |

### 1.4 Riferimenti

* **C12_RAD** — *Requirements Analysis Document* di Kickly (`docs/rad/requisiti.md` e casi d'uso `docs/rad/uc/`).
* **Manuale di installazione** — Guida tecnica per l'installazione e la configurazione dell'ambiente (`docs/manuali/`).
* **Documentazione Stripe Testing** — Carte e comportamenti di prova (`https://docs.stripe.com/testing`).

---

## 2. Accesso alla piattaforma (Web e Android)

*Riferimenti RAD: `RF_ACC_3`, `RF_ACC_4`, `UC_ACC_1`.*

Kickly è utilizzabile direttamente da browser web oppure su dispositivi mobili Android.

### 2.1 Versione Web (GitHub Pages)

1. Apri un browser moderno (Google Chrome, Safari, Firefox o Microsoft Edge) su computer o smartphone.
2. Collegati all'indirizzo ufficiale della demo web: **`https://unisakickly.github.io/kickly/`** *(URL della release pubblicata su GitHub Pages; in caso di aggiornamento del dominio di consegna, verifica il link comunicato dai Project Manager)*.
3. Nella schermata iniziale puoi scegliere **Registrati** per creare un nuovo account oppure **Accedi** se possiedi già le credenziali.

### 2.2 Installazione su Android (file APK)

1. Scarica sul tuo dispositivo Android il file **`kickly.apk`** dalla pagina *Releases* del progetto o dal link condiviso dal team.
2. Apri il file scaricato dal pannello delle notifiche o dall'app **File / Download**.
3. Se Android mostra l'avviso di sicurezza sulle origini sconosciute, tocca **Impostazioni** e abilita **Consenti da questa fonte** per il browser o il gestore file in uso.
4. Tocca **Installa** e, al termine, **Apri** per avviare Kickly.

> **Nota per gli utenti iOS (iPhone / iPad):** la versione nativa per **iOS non è inclusa nella demo** attuale. Gli utenti iPhone o iPad possono comunque utilizzare tutte le funzionalità dell'app accedendo da **Safari** o **Chrome** all'indirizzo web indicato al paragrafo 2.1.

### 2.3 Accesso (Login), Recupero password e Uscita

1. **Accesso:** nella schermata **Accesso**, inserisci **Email** e **Password** e tocca **Accedi**.
2. **Password dimenticata:** nella stessa schermata tocca **Password dimenticata?**, inserisci l'indirizzo email con cui ti sei registrato e conferma per ricevere il link di reimpostazione della password.
3. **Uscita (Logout):** apri le **Impostazioni account** dalla barra superiore della dashboard e tocca **Esci** per chiudere la sessione in sicurezza.

![Schermata iniziale e accesso](../assets/manuale/01-accesso-login.png)

---

## 3. Registrazione, Onboarding e Player Card

*Riferimenti RAD: `RF_ACC_1`, `RF_ACC_2`, `UC_ACC_1`.*

La creazione di un nuovo profilo è guidata in **3 passaggi** (*Passo 1 di 3* → *Passo 3 di 3*).

### 3.1 Registrazione iniziale (Passo 1 di 3)

1. Dalla schermata iniziale tocca **Registrati**.
2. Compila i campi richiesti:
   * **Nome** e **Cognome**
   * **Età** (numero intero)
   * **Email** (indirizzo valido non ancora registrato)
   * **Password** e **Conferma password**
3. Tocca **Continua** per passare alla scelta del ruolo. Se hai già un profilo, puoi toccare **Hai già un account? Accedi**.

### 3.2 Scelta del ruolo (Passo 2 di 3)

1. Nella schermata **Scelta del ruolo**, seleziona una delle due opzioni disponibili:
   * **Giocatore:** per partecipare alle partite, creare o unirti a leghe e votare gli MVP.
   * **Gestore del Campo:** per registrare campi sportivi, impostare tariffe e ricevere pagamenti per le prenotazioni.
2. Conferma la scelta: il ruolo selezionato viene associato in modo definitivo all'account.

### 3.3 Configurazione della Player Card (Passo 3 di 3 — solo Giocatore)

Se hai scelto il ruolo **Giocatore**, si apre la schermata **Player card**:

1. **Ruolo preferito in campo:** seleziona la posizione principale (es. *Portiere*, *Difensore*, *Centrocampista*, *Attaccante*).
2. **Piede dominante:** indica il piede preferito (*Destro*, *Sinistro* o *Ambidestro*).
3. Controlla l'anteprima della tua card (iniziali, nome e riepilogo delle scelte) e tocca **Salva e inizia** per entrare nella dashboard principale.

![Registrazione e configurazione Player Card](../assets/manuale/02-registrazione-player-card.png)

---

## 4. Leghe e Inviti

*Riferimenti RAD: `RF_LEG_1`, `RF_LEG_2`, `RF_LEG_3`, `RF_LEG_4`, `RNF_U_2`, `UC_LEG_1`.*

Una **Lega** è un gruppo stabile di giocatori (ad esempio gli amici del calcetto settimanale) che permette di organizzare partite riservate ai soli iscritti e tenere traccia dello storico degli incontri.

### 4.1 Creare una nuova lega

1. Dalla barra di navigazione inferiore seleziona la scheda **Leghe**.
2. Tocca **Crea lega**.
3. Nella schermata **Crea lega** compila:
   * **Nome della lega** (univoco nel sistema);
   * **Formato predefinito** delle partite (*5vs5*, *6vs6*, *7vs7*, *8vs8*, *9v9*, *10v10* o *11v11*);
   * **Livello di privacy:** **Privata** (accessibile solo tramite codice o link d'invito) oppure **Pubblica** (visibile anche nella ricerca delle leghe pubbliche).
4. Conferma il salvataggio: diventi automaticamente **Amministratore** della lega e vieni reindirizzato alla sua dashboard.

### 4.2 Invitare amici e unirsi a una lega

* **Condividere un invito (Amministratore):**
  1. Apri la lega dalla scheda **Leghe**.
  2. Nella sezione invito della dashboard leggi il **codice invito** univoco e la relativa data di scadenza.
  3. Tocca **Copia codice** per copiarlo negli appunti oppure **Condividi link** per inviarlo su WhatsApp, Telegram o altre app. Se necessario, puoi toccare **Rigenera codice** per invalidare il vecchio codice e crearne uno nuovo.
* **Unirsi tramite codice o link:**
  1. Nella scheda **Leghe** tocca **Unisciti** (oppure apri direttamente il link di invito ricevuto).
  2. Nella schermata **Unisciti a una lega**, incolla o digita il **Codice invito** nell'apposito campo.
  3. Tocca **Conferma e unisciti**: compare la conferma *"Ti sei unito alla lega"* e accedi subito al gruppo.
* **Unirsi a una lega pubblica:**
  1. Nella scheda **Leghe** tocca **Cerca leghe pubbliche**.
  2. Seleziona la lega desiderata dall'elenco e tocca **Unisciti alla lega**.

### 4.3 Dashboard della lega e gestione membri

Aprendo una lega visualizzi:

* **Intestazione e dettagli:** nome, formato, privacy e pulsante **Modifica** (visibile agli amministratori per aggiornare i dettagli della lega).
* **Membri:** numero totale ed elenco dei partecipanti con indicazione del ruolo. L'amministratore può promuovere un altro membro ad amministratore o rimuoverlo dalla lega.
* **Prossime partite e Storico:** elenco delle partite di lega in programma (con il pulsante **Crea partita di lega**) e archivio degli incontri già conclusi.

![Dashboard della lega e codice invito](../assets/manuale/03-dashboard-lega.png)

---

## 5. Partite e Gestione delle Presenze (RSVP)

*Riferimenti RAD: `RF_PAR_1`, `RF_PAR_2`, `RF_PAR_3`, `UC_PAR_1`.*

### 5.1 Consultare le partite disponibili

Nella schermata principale (**Dashboard**) trovi due elenchi:

* **Le mie partite:** gli incontri che hai organizzato o a cui hai già risposto.
* **Partite pubbliche:** le partite aperte a tutti i giocatori con posti ancora disponibili, dove puoi toccare **Unisciti** o aprire il dettaglio.

### 5.2 Creare una nuova partita (Organizzatore)

1. Tocca **Crea partita** dalla dashboard principale (oppure **Crea partita di lega** dalla dashboard di una lega per creare una partita riservata ai membri).
2. Nel modulo di creazione imposta:
   * **Campo / Struttura sportiva:** scegli un campo dall'elenco delle strutture registrate;
   * **Data:** seleziona dal calendario una data futura;
   * **Fascia oraria:** scegli uno degli slot orari liberi mostrati per il campo nella data selezionata (gli slot già occupati o fuori orario di apertura non sono prenotabili);
   * **Tipologia e numero partecipanti:** ad esempio *5vs5* con *10* giocatori totali;
   * **Visibilità:** **Pubblica** oppure **Privata** (di lega).
3. Tocca **Crea partita** per aprire la schermata **Riepilogo partita**, dove l'app calcola automaticamente la **quota individuale** dividendo il costo orario del campo per il numero di partecipanti.
4. Verifica i dati (se vuoi cambiarli tocca **Modifica i dati**) e tocca **Pubblica la partita**.
5. La partita viene pubblicata in stato **Aperta**, lo slot del campo viene riservato e tu risulti automaticamente iscritto come Organizzatore.

![Creazione e riepilogo della partita](../assets/manuale/04-creazione-partita.png)

### 5.3 Rispondere a una partita (RSVP) e posti disponibili

Nella schermata **Dettaglio partita** puoi visualizzare lo stato dell'incontro, il campo, la quota per giocatore, i posti rimasti e la sezione **Squadra convocata**.

* **Confermare la presenza:** tocca **Ci sono**. Il tuo nominativo viene aggiunto ai convocati e il contatore dei posti disponibili si aggiorna in tempo reale per tutti gli utenti.
* **Declinare / Disdire la presenza:** tocca **Non ci sono** (se avevi già confermato, il tuo posto viene liberato immediatamente e torna disponibile per altri giocatori).
* **Nota sull'opzione "Forse" e lista d'attesa:** nella versione attuale dell'interfaccia i pulsanti rapidi di risposta sono **Ci sono** (conferma) e **Non ci sono** (rifiuto/disdetta). Quando tutti i posti richiesti sono confermati, la partita passa automaticamente allo stato **Completa** e non accetta nuove adesioni finché un partecipante non libera un posto toccando **Non ci sono**.

### 5.4 Annullare una partita (Organizzatore)

1. Apri il **Dettaglio partita** di un incontro che hai creato.
2. Tocca **Annulla partita** e conferma nella finestra di dialogo.
3. L'annullamento è consentito entro i limiti temporali previsti prima del calcio d'inizio (almeno 24 ore prima per le partite con prenotazione attiva):
   * lo stato della partita diventa **Annullata**;
   * lo slot orario presso il campo sportivo viene sbloccato;
   * tutti i giocatori iscritti ricevono una notifica di cancellazione;
   * se erano già state versate quote, viene avviato automaticamente il rimborso.

![Dettaglio partita e gestione presenze RSVP](../assets/manuale/05-dettaglio-partita-rsvp.png)

---

## 6. Pagamenti e Rimborsi (Modalità Test)

*Riferimenti RAD: `RF_PAG_1`, `RF_PAG_2`, `RF_PAG_3`, `RF_PAG_4`, `UC_PAG_1`.*

### 6.1 Come viene calcolata la quota

La quota individuale di partecipazione è sempre pari al **prezzo orario del campo diviso il numero totale di partecipanti previsti** (arrotondata al centesimo superiore se necessario):

$$\text{Quota per giocatore} = \frac{\text{Tariffa oraria del campo}}{\text{Numero di partecipanti}}$$

* **Esempio pratico:** se il campo costa **60,00 €** all'ora e la partita è un **5vs5** da **10 giocatori**, la quota per ciascun giocatore è pari a **6,00 €** ($60{,}00 / 10 = 6{,}00\text{ €}$).
* **Commissione Kickly (8%):** sul lato giocatore non viene aggiunto alcun sovrapprezzo alla quota. La commissione della piattaforma (**8%** sull'importo della prenotazione) viene trattenuta a carico del **Gestore del Campo**, che riceve quindi la tariffa al netto della commissione.

### 6.2 Versare la propria quota (Stripe in modalità test)

> **Importante — Modalità Test attiva:** il sistema di pagamento integrato tramite **Stripe** funziona esclusivamente in **ambiente di test (Sandbox)**. **Non viene effettuato alcun addebito reale** su carte di credito o conti correnti: non inserire mai numeri di carte reali.

1. Quando la partita raggiunge il numero previsto di partecipanti (stato **Completa**), nel **Dettaglio partita** diventa attivo il pulsante **Paga la quota** (con indicazione del termine entro cui versare e del numero di quote ancora mancanti).
2. Tocca **Paga la quota** per aprire la schermata di pagamento con il riepilogo dell'importo dovuto.
3. Tocca **Conferma e paga** e, nella schermata Stripe di prova, inserisci i seguenti dati di test:
   * **Numero carta:** `4242 4242 4242 4242`
   * **Data di scadenza:** qualsiasi mese/anno futuro (es. `12/28`)
   * **CVC (codice di sicurezza):** qualsiasi codice a 3 cifre (es. `123`)
   * **Intestatario / CAP:** nome di fantasia e un CAP a 5 cifre (es. `84029`)
4. Conferma l'operazione: al rientro nell'app compare la schermata di esito positivo e puoi toccare **Torna alla partita** (in caso di attesa di conferma puoi usare **Verifica esito** o **Riprova il pagamento**).
5. Quando tutti i partecipanti hanno versato la propria quota, la prenotazione del campo risulta **Confermata** e l'accredito netto viene predisposto per il Gestore del Campo.

### 6.3 Rimborsi automatici

Se una partita già pagata (o con quote parzialmente versate) viene **annullata dall'Organizzatore** nei termini consentiti, oppure se non tutte le quote vengono saldate entro la scadenza prevista, Kickly avvia automaticamente la procedura di **rimborso** delle quote già incassate. Nel dettaglio della partita la sezione dedicata mostra lo stato del rimborso effettuato.


---

## 7. Voto MVP, Classifica e Notifiche

*Riferimenti RAD: `RF_POS_1`, `RF_POS_2`, `RF_NOT_1`, `RF_NOT_2`, `UC_MVP_1`.*

### 7.1 Votare il migliore in campo (MVP)

Al termine dell'incontro, quando la partita passa allo stato **Conclusa**:

1. Apri il **Dettaglio partita** (oppure tocca la notifica in-app di apertura votazione) e seleziona **Vota l'MVP**.
2. Nella schermata **Votazione MVP** visualizzi l'elenco dei **Convocati della partita**.
3. Seleziona il giocatore che ritieni abbia disputato la miglior prestazione e tocca **Conferma voto**.
4. **Regole di voto:**
   * ogni partecipante può esprimere **un solo voto** per partita;
   * il voto è **anonimo** e **non può essere modificato** dopo la conferma;
   * al termine della finestra di voto, il giocatore più votato ottiene il titolo di **MVP** della partita.

### 7.2 Consultare la Classifica e le statistiche

Nella sezione **Classifica** puoi confrontare il rendimento dei giocatori della community o della tua lega in base a:

* titoli **MVP** vinti e voti ricevuti;
* **gol** segnati e **assist** serviti nelle partite disputate.

### 7.3 Notifiche in-app e notifiche push

* **Centro notifiche in-app:** Kickly invia notifiche interne all'applicazione per avvisarti degli eventi principali (nuove convocazioni, conferma o annullamento di una partita, apertura delle quote da pagare, apertura del sondaggio MVP).
* **Preferenze notifiche:** dalla sezione impostazioni/notifiche puoi attivare o disattivare le singole categorie di avvisi in base alle tue preferenze.
* **Notifiche push di sistema:** le notifiche push sul dispositivo sono supportate **solo sull'app Android** (tramite Firebase Cloud Messaging). Sulla versione Web (e quindi su iOS tramite browser) gli aggiornamenti restano comunque consultabili nel centro notifiche interno all'app.


---

## 8. Rete Sociale, Sicurezza degli Accessi e Privacy

*Riferimenti RAD: `RF_SS_1`, `RF_SS_2`, `RNF_L_1`, `UC_SS_1`.*

### 8.1 Condivisione delle partite e connessioni tra giocatori

* **Condividere una partita pubblica:** nel **Dettaglio partita** di un incontro pubblico a cui sei iscritto, utilizza il comando di **condivisione** per generare il link univoco della partita e inviarlo su WhatsApp, Telegram o copiarlo negli appunti per invitare altri giocatori.
* **Interazioni tra giocatori:** all'interno delle leghe e delle partite puoi consultare la **Player Card** e le statistiche dei compagni di squadra per conoscere ruolo, piede preferito e storico MVP. *(Nota: eventuali funzionalità aggiuntive di rete sociale come richieste di amicizia dirette ed endorsement delle singole abilità tecniche saranno rese visibili nel profilo giocatore con il rilascio dei relativi moduli).*

### 8.2 Avviso di accesso da nuovo dispositivo (Security Alert)

Per proteggere l'account da accessi non autorizzati, Kickly confronta il dispositivo utilizzato per il login con quelli già associati al tuo profilo: se accedi da un browser o uno smartphone mai usato prima, il sistema registra il nuovo dispositivo e invia un'**email di avviso di sicurezza** all'indirizzo dell'account.

### 8.3 Gestione dei dati personali e richiesta di cancellazione account (GDPR)

In conformità al Regolamento Europeo sulla Protezione dei Dati (GDPR, artt. 15–22) e al requisito legale `RNF_L_1` del progetto:

* **Modifica dei dati del profilo:** puoi aggiornare in qualunque momento i tuoi dati sportivi (ruolo e piede preferito nella Player Card) e le preferenze delle notifiche direttamente dall'app.
* **Come funziona la chiusura/cancellazione dell'account:** nel database e nel modello di sicurezza di Kickly la cancellazione non esegue un'eliminazione fisica immediata e distruttiva dei record storici (che altererebbe lo storico delle partite e delle transazioni già concluse dagli altri utenti), bensì imposta lo stato dell'account su **`in_cancellazione`** con presa in carico e **anonimizzazione dei dati personali entro 30 giorni** dalla richiesta, bloccando contestualmente l'accesso operativo al profilo.
* **Come richiedere esportazione dati o cancellazione:** nella schermata attuale **Impostazioni account** è disponibile il comando diretto **Esci** (logout); per esercitare il diritto di accesso/esportazione dei dati personali o avviare la procedura di cancellazione entro 30 giorni, invia una richiesta dall'indirizzo email registrato ai referenti del progetto (Project Manager indicati nell'intestazione di questo manuale).


---

## 9. Guida per il Gestore del Campo

*Riferimenti RAD: `RF_ACC_1`, `RF_PAG_2`, `UC_ACC_1`, `UC_PAG_1`.*

### 9.1 Configurare i campi della struttura sportiva

Quando accedi con un account registrato come **Gestore del Campo**, si apre la **Dashboard Gestore**:

1. Nella sezione **Campi**, tocca **Aggiungi un campo** (oppure seleziona un campo esistente per modificarlo).
2. Compila i dati della struttura:
   * **Denominazione:** il nome del campo (es. *Campo 1 — Sintetico 5vs5*);
   * **Indirizzo:** via, numero civico e città dell'impianto;
   * **Costo per ora (€):** la tariffa oraria complessiva del campo (es. `60.00`);
   * **Disponibilità settimanale:** seleziona il giorno di inizio e di fine apertura (es. *Dal Lunedì alla Domenica*) e imposta l'orario di apertura (**Apre**) e di chiusura (**Chiude**).
3. Tocca **Salva configurazione**: il campo diventa immediatamente selezionabile dai giocatori durante la creazione delle partite.

### 9.2 Onboarding Stripe (modalità test) e gestione prenotazioni/accrediti

1. **Collegamento conto di incasso (Stripe Connect in test):** nella **Dashboard Gestore** segui il riquadro dedicato al collegamento del profilo pagamenti per abilitare la ricezione automatica delle quote. In ambiente dimostrativo l'onboarding avviene tramite **Stripe Test Mode**, senza movimentazione di denaro reale.
2. **Monitoraggio prenotazioni e accrediti:** nella sezione **Tutte le prenotazioni e gli accrediti** puoi controllare:
   * gli importi **In attesa di accredito** (partite create o in fase di raccolta quote);
   * le prenotazioni **Confermate** (tutte le quote versate dai giocatori);
   * per ciascuna prenotazione, il dettaglio **Netto per te**, ovvero la tariffa oraria del campo **al netto della commissione Kickly (8%)**, accreditata automaticamente al completamento dei pagamenti.


---

## 10. Scenario guidato completo: la prima partita di Marco

Puoi usare questo percorso end-to-end per verificare personalmente tutte le funzioni principali di Kickly sull'app reale:

1. **Registrazione e Player Card:** Marco apre Kickly, tocca **Registrati**, inserisce nome (*Marco*), cognome (*Rossi*), età (*24*), email di test e password, sceglie il ruolo **Giocatore**, imposta *Centrocampista* e piede *Destro* nella **Player card** e tocca **Salva e inizia**.
2. **Ingresso in una lega:** Marco apre la scheda **Leghe**, tocca **Unisciti**, inserisce il codice invito ricevuto dagli amici e tocca **Conferma e unisciti**.
3. **Adesione a una partita (RSVP):** nella **Dashboard** Marco apre una partita *5vs5* da 10 giocatori su un campo da *60,00 €/ora* e tocca **Ci sono**. Quando il decimo giocatore conferma, lo stato della partita passa a **Completa**.
4. **Pagamento della quota in test:** Marco apre il **Dettaglio partita**, tocca **Paga la quota** (`6,00 €`), preme **Conferma e paga**, inserisce la carta di test `4242 4242 4242 4242` con scadenza futura `12/28` e CVC `123`, completa il pagamento e torna alla partita.
5. **Voto MVP a fine gara:** una volta che la partita passa allo stato **Conclusa**, Marco tocca **Vota l'MVP**, seleziona il compagno migliore in campo e preme **Conferma voto**.


---

## 11. Domande Frequenti (FAQ)

1. **Posso cambiare il mio ruolo da Giocatore a Gestore del Campo dopo la registrazione?**  
   No. La scelta del ruolo effettuata al Passo 2 della registrazione è definitiva. Per operare con entrambi i ruoli è necessario creare un secondo account utilizzando un diverso indirizzo email.

2. **Perché il pulsante "Paga la quota" non è ancora attivo nella schermata della partita?**  
   Il pagamento delle quote si attiva solo quando la partita raggiunge il numero esatto di partecipanti previsti (stato **Completa**). Finché la partita è in stato **Aperta**, i giocatori possono soltanto confermare o annullare la propria presenza (**Ci sono** / **Non ci sono**).

3. **Verranno addebitati soldi veri se inserisco una carta di credito?**  
   No. Kickly utilizza Stripe in **modalità test**: non vengono accettate né addebitate carte reali. Per completare un pagamento di prova devi usare esclusivamente la carta test `4242 4242 4242 4242` con una data di scadenza futura e un CVC a 3 cifre qualsiasi.

4. **Cosa succede se un giocatore paga la sua quota ma la partita viene annullata?**  
   Se l'Organizzatore annulla la partita entro i termini consentiti (oppure se uno dei partecipanti non versa la propria quota entro la scadenza), il sistema avvia automaticamente il **rimborso** delle quote già versate e libera lo slot orario sul calendario del campo.

5. **Fino a quando l'Organizzatore può annullare una partita?**  
   L'Organizzatore può annullare l'incontro dal **Dettaglio partita** finché non è scaduto il limite temporale previsto prima dell'inizio della gara (24 ore prima del calcio d'inizio per le partite con prenotazione attiva). Oltre tale soglia il pulsante di annullamento non è più utilizzabile.

6. **Posso modificare il mio voto MVP dopo averlo confermato?**  
   No. Per garantire l'imparzialità della votazione, il voto MVP è anonimo, unico per ogni partita e non modificabile dopo aver premuto **Conferma voto**.

7. **Posso usare Kickly su iPhone o iPad?**  
   Sì, tramite browser web (Safari o Chrome) collegandoti all'indirizzo `https://unisakickly.github.io/kickly/`. Il pacchetto installabile (**APK**) è invece disponibile solo per dispositivi **Android**, che sono anche gli unici a ricevere le notifiche push di sistema.

8. **Quanto trattiene Kickly al Gestore del Campo su ogni prenotazione?**  
   Kickly applica una commissione piattaforma dell'**8%** sull'importo della prenotazione a carico del Gestore del Campo (i giocatori pagano esattamente la quota risultante dalla divisione della tariffa oraria per il numero di posti, senza costi aggiuntivi).

---

## 12. Risoluzione dei problemi

| Problema riscontrato | Causa probabile | Soluzione |
|---|---|---|
| **Impossibile selezionare uno slot orario durante la creazione della partita** | Lo slot scelto è già occupato da un'altra partita sullo stesso campo oppure ricade fuori dagli orari di apertura impostati dal gestore. | Scegli una fascia oraria libera tra quelle proposte per quel giorno oppure cambia data/campo. |
| **Errore durante il pagamento con carta** | È stato inserito un numero di carta reale oppure una data di scadenza già passata. | Utilizza esclusivamente la carta di test Stripe `4242 4242 4242 4242` con scadenza futura (es. `12/28`) e CVC a 3 cifre (es. `123`). |
| **Il codice invito di una lega non viene accettato** | Il codice contiene spazi accidentali, è stato digitato in modo errato oppure è scaduto / stato rigenerato dall'amministratore. | Chiedi all'amministratore della lega di verificare la scadenza nella dashboard della lega o di toccare **Rigenera codice** e inviarti il nuovo link. |
| **Non ricevo le notifiche push sullo smartphone** | Stai utilizzando l'app da browser web oppure hai negato i permessi di notifica ad Android. | Su Android verifica che le notifiche siano consentite nelle impostazioni di sistema dell'app; su Web/iOS consulta il centro notifiche interno all'app. |
| **Errore di connessione durante il salvataggio o l'accesso** | Connessione Internet assente o instabile durante l'invio dei dati al server. | Verifica la connessione dati o Wi-Fi e premi **Riprova** nella schermata corrente: i dati inseriti nel modulo non vengono persi. |
| **Schermata bianca o versione non aggiornata su Web** | Cache del browser non aggiornata dopo una nuova release su GitHub Pages. | Ricarica forzatamente la pagina (`Ctrl + Shift + R` su Windows/Linux o `Cmd + Shift + R` su Mac) oppure svuota la cache del browser per il sito. |
