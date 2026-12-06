# Test Plan – C12 Kickly

| | |
|---|---|
| **Riferimento** | C12_TP |
| **Versione** | 0.1 |
| **Data** | 26/11/2026 |
| **Destinatario** | Prof.ssa Filomena Ferrucci, Prof. Fabio Palomba |
| **Presentato da** | Mario Celzo, Renato Mancino |
| **Approvato da** | |

*404 Team Not Found – C12*

## Revision History

| Data | Versione | Descrizione | Autori |
|---|---|---|---|
| 26/11/2026 | 0.1 | Scheletro del documento | RM,MC |
| 27/11/2026 | 0.2 | Sistemata la sezione 4. Feature da testare/non testare | GKV |
| 28/11/2026 | 0.3 | Aggiunti test case sez. 11.5 Gestione Strutture e Pagamenti | PS |
| 28/11/2026 | 0.4 | Aggiunti test case sez. 11.2 Gestione Leghe e Inviti | GV |
| 29/11/2026 | 0.5 | Aggiunti test case sez. 11.1 Gestione Utenza | FN |
| 29/11/2026 | 0.6 | Controllo generale, correzione piccoli errori | SS |
| 29/11/2026 | 0.7 | Completata sez. 10 Responsabilità | SS |
| 29/11/2026 | 0.8 | Completata sez. 9 Materiale di Testing | SS |
| 30/11/2026 | 0.9 | Revisione: correzioni da RAD e decisione di progetto, aggiunto TC_3.2_5 | SS |
| 30/11/2026 | 0.10 | Completate sez. 6 (Approccio), sez. 7 (Sospensione e ripristino) e aggiornato sez. 12 (Glossario) | AT |

## Team Members

| Nome | Acronimo | Contatto |
|---|---|---|
| Mario Celzo | MC | m.celzo@studenti.unisa.it |
| Renato Mancino | RM | r.mancino10@studenti.unisa.it |
| Francesco Nuzzolo | FN | francesconuzzolo0@gmail.com |
| Gabriele Karol Vicinanza | GKV | g.vicinanza24@studenti.unisa.it |
| Giuseppe Sarlo | GS | g.sarlo2@studenti.unisa.it |
| Antonio Tolino | AT | antoniotlino04@gmail.com |
| Pietro Senatore | PS | p.senatore32@studenti.unisa.it |
| Simona Sceral | SS | s.sceral@studenti.unisa.it |

## Sommario

- [1. Introduzione](#1-introduzione)
- [2. Relazione con altri documenti](#2-relazione-con-altri-documenti)
- [3. Panoramica del sistema](#3-panoramica-del-sistema)
- [4. Features da testare/da non testare](#4-features-da-testareda-non-testare)
- [5. Pass/Fail criteria](#5-passfail-criteria)
- [6. Approccio](#6-approccio)
  - [6.1 Testing di Sistema](#61-testing-di-sistema)
  - [6.2 Testing di Unità](#62-testing-di-unità)
- [7. Sospensione e ripristino](#7-sospensione-e-ripristino)
- [8. Test deliverables](#8-test-deliverables)
- [9. Materiale di testing](#9-materiale-di-testing)
- [10. Responsabilità](#10-responsabilità)
- [11. Test cases](#11-test-cases)
  - [11.1 Gestione Utenza](#111-gestione-utenza)
    - [11.1.1 Registrazione Gestore (RF_ACC_1)](#1111-registrazione-gestore-rf_acc_1)
    - [11.1.2 Registrazione Giocatore (RF_ACC_2)](#1112-registrazione-giocatore-rf_acc_2)
    - [11.1.3 Autenticazione (RF_ACC_3)](#1113-autenticazione-rf_acc_3)
  - [11.2 Gestione Leghe e Inviti](#112-gestione-leghe-e-inviti)
    - [11.2.1 Creazione e gestione lega (RF_LEG_1)](#1121-creazione-e-gestione-lega-rf_leg_1)
    - [11.2.2 Generatore e gestione inviti (RF_LEG_2)](#1122-generatore-e-gestione-inviti-rf_leg_2)
  - [11.3 Gestione Partite e RSVP](#113-gestione-partite-e-rsvp)
    - [11.3.1 Creazione partita (RF_PAR_1)](#1131-creazione-partita-rf_par_1)
    - [11.3.2 Gestione RSVP (RF_PAR_2)](#1132-gestione-rsvp-rf_par_2)
    - [11.3.3 Annullamento partita (RF_PAR_3)](#1133-annullamento-partita-rf_par_3)
  - [11.4 Gestione Voto MVP e Notifiche](#114-gestione-voto-mvp-e-notifiche)
    - [11.4.1 Voto MVP (RF_POS_1)](#1141-voto-mvp-rf_pos_1)
  - [11.5 Gestione Strutture e Pagamenti](#115-gestione-strutture-e-pagamenti)
    - [11.5.1 Pagamento quota (RF_PAG_1)](#1151-pagamento-quota-rf_pag_1)
    - [11.5.2 Ricezione pagamento campo (RF_PAG_2)](#1152-ricezione-pagamento-campo-rf_pag_2)
    - [11.5.3 Rimborso quote (RF_PAG_3)](#1153-rimborso-quote-rf_pag_3)
  - [11.6 Gestione Rete Sociale e Sicurezza](#116-gestione-rete-sociale-e-sicurezza)
- [12. Glossario](#12-glossario)

## 1. Introduzione

Kickly è un'applicazione mobile che ha come obiettivo ridurre le difficoltà organizzative di una partita di calcio amatoriale. Al posto di chat, telefonate e pagamenti in contanti offre a Giocatori e Gestori del Campo un unico ambiente in cui gestire l'intera partita: la raccolta delle adesioni, la prenotazione del campo con il versamento in app della quota individuale e, a fine incontro, il voto dell'MVP con l'aggiornamento di statistiche e storico.

Il Test Plan ha il compito di pianificare le attività di testing con cui verrà verificato il corretto funzionamento di Kickly.

Nel documento sono descritti il legame con gli altri documenti di progetto (sez. 2), la panoramica del sistema (sez. 3), le funzionalità che verranno testate e quelle escluse (sez. 4), i criteri di Pass/Fail (sez. 5), le strategie di testing adottate (sez. 6), i criteri di sospensione e ripristino (sez. 7), i documenti prodotti (sez. 8), il materiale e gli strumenti necessari (sez. 9), le responsabilità del team (sez. 10), i test case (sez. 11) e il glossario (sez. 12). L'obiettivo è rilasciare un'applicazione affidabile e con meno errori possibile.

## 2. Relazione con altri documenti

Questo documento fa riferimento ai documenti prodotti fino all'inizio dell'implementazione e verrà aggiornato dopo il rilascio degli altri documenti. I test case sono basati sulle funzionalità del sistema, individuate e raccolte nei documenti di progetto, ai quali il Test Plan è collegato come segue.

**Relazioni con il Requirements Analysis Document (RAD)**

I test case pianificati nel Test Plan sono elaborati in relazione ai requisiti funzionali ad alta priorità selezionati nella sezione 4, presenti nel RAD (versione 2.9) e nella relativa Matrice di Tracciabilità; ogni test case deve poter essere ricondotto a un requisito. Per i requisiti non funzionali non sono previsti test case.

**Relazioni con il System Design Document (SDD)**

I test case pianificati nel Test Plan devono rispettare la suddivisione in sottosistemi presentata nell'SDD (versione 1.4): le sei gestioni della sezione 11 corrispondono ai sei sottosistemi di dominio dell'SDD.

**Relazioni con la Test Case Specification (TCS)**

La Test Case Specification concretizza i test frame e i test case pianificati nella sezione 11 del presente Test Plan. Per ciascun test case definito tramite Category Partition, la TCS specifica le pre-condizioni di sistema, i valori concreti degli input nel flusso di eventi e l'oracolo atteso (risultato e motivazione dell'eventuale errore), mantenendo una corrispondenza biunivoca sugli identificativi (Test case ID) e sui test frame qui stabiliti.

## 3. Panoramica del sistema

Il sistema si basa su un'architettura Client/Server organizzata a tre strati, che consente una separazione chiara delle responsabilità:

- **Presentation**: le classi boundary, con cui l'utente interagisce con il sistema;
- **Domain**: le classi control ed entity, che realizzano la logica applicativa;
- **Data**: l'accesso ai dati persistenti tramite il design pattern Repository.

Per lo sviluppo del client mobile viene utilizzato Flutter (linguaggio Dart), che consente di realizzare un'unica base di codice per Android e iOS.

Il backend è un BaaS (Backend as a Service) basato su Supabase, di cui si utilizzano:

- il database PostgreSQL, per la persistenza dei dati, protetto da policy di Row Level Security (RLS);
- il servizio di autenticazione;
- il servizio Realtime, per l'aggiornamento in tempo reale dei client;
- le Edge Functions, per la logica critica: contatore RSVP, pagamenti, notifiche, email e cancellazione dell'account.

Il sistema si appoggia inoltre ai seguenti servizi esterni:

- Stripe Connect, per l'incasso delle quote, gli accrediti al Gestore del Campo e i rimborsi;
- Firebase Cloud Messaging (FCM), per le notifiche push;
- un servizio email, per il recupero della password e l'allerta sugli accessi.

## 4. Features da testare/da non testare

Di seguito la lista delle feature di cui si effettuerà il testing per le varie gestioni:

- **Gestione Utenza**
  - Registrazione Gestore (RF_ACC_1)
  - Registrazione Giocatore (RF_ACC_2)
  - Autenticazione (RF_ACC_3)
- **Gestione Leghe e Inviti**
  - Creazione e Gestione Lega (RF_LEG_1)
  - Generatore e Gestione Inviti (RF_LEG_2)
- **Gestione Partite e RSVP**
  - Creazione Partita (RF_PAR_1)
  - Gestione RSVP (RF_PAR_2)
  - Annullamento Partita (RF_PAR_3)
- **Gestione Voto MVP e Notifiche**
  - Voto MVP (RF_POS_1)
- **Gestione Strutture e Pagamenti**
  - Pagamento Quota (RF_PAG_1)
  - Ricezione Pagamento Campo (RF_PAG_2)
  - Rimborso Quote (RF_PAG_3)

Le attività di testing non coinvolgeranno le funzionalità correlate a requisiti funzionali di media priorità: Recupero Password (RF_ACC_4), Gestione Membri e Amministrazione Lega (RF_LEG_3), Stato Pagamenti (RF_PAG_4), Condivisione Partita (RF_SS_1), Accesso Sospetto (RF_SS_2), Statistica Giocatori (RF_POS_2) e Gestione Preferenze Notifiche (RF_NOT_2). Per questo motivo la gestione Rete Sociale e Sicurezza non prevede test case.

Saranno inoltre escluse le funzionalità che non richiedono l'input manuale dell'utente, come le attività limitate alla sola visualizzazione di dati (RF_LEG_4) e le notifiche inviate automaticamente dal sistema (RF_NOT_1).

I requisiti Ricezione Pagamento Campo (RF_PAG_2) e Rimborso Quote (RF_PAG_3), pur essendo eseguiti dal sistema, sono inclusi nel testing perché movimentano denaro e conseguono ad azioni degli utenti, come il pagamento delle quote, il loro mancato versamento entro il termine o l'annullamento della partita.

## 5. Pass/Fail criteria

L'obiettivo del testing è identificare la presenza di errori (faults) nel sistema, per poi correggerli.

Per valutare l'esito di un test case si usa un oracolo: il risultato atteso dall'esecuzione, ricavato dai requisiti e scritto prima di eseguire il test.

Un test case è superato (pass) se, dato un input al sistema, l'output restituito corrisponde all'output atteso dall'oracolo. Un test case è fallito (fail) se, dato un input al sistema, l'output restituito è diverso da quello atteso dall'oracolo; il fallimento è registrato in un Test Incident Report.

L'intera fase di testing è considerata valida se e solo se sono rispettati questi vincoli:

- tutti i requisiti funzionali ad alta priorità scelti nella sezione 4 sono testati;
- si esegue un test di regressione ogni volta che si aggiungono o si modificano caratteristiche del sistema;
- si raggiunge una coverage delle righe non inferiore al 75%, misurata dalla CI con `flutter test --coverage`.

## 6. Approccio

Il testing dell'intero sistema Kickly sarà articolato in tre fasi:

- Testing di sistema
- Testing di integrazione
- Testing di unità

La progettazione seguirà l'ordine indicato, mentre l'esecuzione avverrà in ordine inverso. I test case di sistema vengono progettati prima dell'implementazione nella sezione 11 di questo documento, saranno poi perfezionati nella Test Case Specification e in fase di esecuzione. I test di unità saranno invece progettati durante l'implementazione.

### 6.1 Testing di Sistema

Mentre il testing di unità e quello di integrazione cercano i fault all'interno del sistema, il testing di sistema accerterà che Kickly, nel suo insieme, soddisfi i requisiti funzionali e non funzionali definiti nel Requirements Analysis Document.

Lo strumento scelto è Patrol, un framework open source per Flutter che automatizza i test end-to-end: riproducendo le azioni di un utente reale sull'applicazione, permette di controllare che tutte le componenti collaborino come previsto.

Il testing di sistema comprende le seguenti attività.

**Functional Testing**
Cerca le differenze tra il sistema e i requisiti funzionali, concentrandosi sulle funzionalità ad alta priorità selezionate nella sezione 4, le più rilevanti per l'utente e più esposte a criticità.

**Performance Testing**
Cerca le differenze tra il sistema e i Design Goal definiti nel System Design Document. L'esecuzione non è garantita a causa del budget limitato.

**Pilot Testing**
L'applicazione sarà installata e utilizzata da un gruppo ristretto di utenti. L'esecuzione non è garantita a causa del budget limitato.

**Acceptance Testing**
Sarà svolto un benchmark test limitato al functional testing, nel quale i Project Manager assumeranno il ruolo del cliente.

**Installation Testing**
L'applicazione sarà installata nell'ambiente di destinazione (Android e iOS). L'esecuzione non è garantita a causa del budget limitato.

### 6.2 Testing di Unità

I test di unità si concentrano sull'interazione tra le classi Control del livello Domain e i Repository del livello Data, essenziale nell'architettura di Kickly perché l'accesso ai dati passa dai Repository.

L'obiettivo è isolare le singole unità di codice e assicurare che ogni Control invochi i metodi dei Repository in modo preciso e coerente, così che le operazioni di lettura e modifica dei dati siano corrette.

A questo scopo i Repository vengono sostituiti da mock, versioni semplificate e controllabili del loro comportamento. I Control sono così testati in isolamento, senza dipendere da Supabase o da altri servizi esterni. Si utilizzeranno `flutter_test` e `mocktail`.

Struttura dei test:

- **Importazioni**: si importano i moduli necessari, tra cui il Control da testare e i Repository da simulare.
- **Inizializzazione**: in `setUp` si prepara l'ambiente, istanziando il Control e creando i mock dei Repository.
- **Esecuzione dei test**: ogni test verifica specifiche interazioni, controllando i risultati con `expect` e le chiamate ai metodi con `verify`.
- **Pulizia post-test**: in `tearDown` si ripulisce l'ambiente per evitare interferenze tra test successivi.

I test di unità dovranno confermare che ogni Control gestisca correttamente le interazioni con i Repository simulati, garantendo l'affidabilità della logica di business.

## 7. Sospensione e ripristino

**Criteri di sospensione**

Il testing non viene sospeso fino alla sua terminazione, nemmeno in caso di failure (comportamento osservato diverso dall'oracolo, registrato in un Test Incident Report secondo la sezione 5). L'esecuzione può essere sospesa solo se si riscontra un errore nella definizione o nella configurazione del test, o dell'ambiente di test, che renda impossibile proseguire in modo valido. In tal caso il test o l'ambiente vengono corretti prima di riprendere.

**Criteri di ripristino**

Il testing riprende una volta risolto l'errore nella definizione del test o dell'ambiente, ripetendo i test case non completati a causa della sospensione. Dopo la correzione di un fault si ripetono i test case falliti e si eseguono i test di regressione sulle parti modificate o collegate, verificando l'esito rispetto all'oracolo definito nella sezione 5.

## 8. Test deliverables

I documenti che saranno prodotti durante questa fase sono i seguenti:

- Test Plan;
- Test Case Specification.

Ulteriori documenti saranno prodotti durante le prossime fasi.

## 9. Materiale di testing

Le risorse che verranno utilizzate per l'esecuzione del testing si compongono di materiale redatto in precedenza, risorse hardware e risorse software.

Per quanto concerne il materiale redatto, le risorse utilizzate saranno il Requirements Analysis Document, il System Design Document, che identificheranno le componenti da testare.

Relativamente alla componente hardware, sono necessari i computer di sviluppo del team e dispositivi mobili Android e iOS, oppure i relativi emulatori (Android Emulator e iOS Simulator), su cui installare ed eseguire l'applicazione.

Per quanto riguarda i tool software, come indicato nella Sez. 6, verrà utilizzato il Flutter SDK con il pacchetto `flutter_test` per il testing di unità e il pacchetto `integration_test` (eventualmente con Patrol) per il testing di sistema; per il mocking delle componenti del livello Data verrà utilizzata la libreria `mocktail`.

Il backend verrà testato su un'istanza Supabase dedicata al testing (database PostgreSQL ed Edge Functions), mentre i pagamenti verranno simulati con Stripe in modalità test, senza transazioni reali.

Infine, verranno utilizzate le GitHub Actions per l'integrazione continua (CI) e per la misura della coverage delle righe.

## 10. Responsabilità

I sei Team Member del progetto sono suddivisi per gestione: ciascuno si occupa della scrittura dei test case (sez. 11 e Test Case Specification), dell'esecuzione dei test e della correzione dei fault della propria gestione, come riportato di seguito:

- Gestione Utenza: Francesco Nuzzolo (FN)
- Gestione Leghe e Inviti: Gabriele Karol Vicinanza (GKV)
- Gestione Partite e RSVP: Giuseppe Sarlo (GS)
- Gestione Voto MVP e Notifiche: Antonio Tolino (AT)
- Gestione Strutture e Pagamenti: Pietro Senatore (PS)
- Revisione della Test Case Specification e del Test Plan, Test Incident Report e Test Summary Report: Simona Sceral (SS)

I due Project Manager, Mario Celzo (MC) e Renato Mancino (RM), revisionano i documenti di testing e simulano la figura del cliente durante l'acceptance testing.

Ogni Team Member conoscerà tutto il lato di testing del sistema realizzato.

## 11. Test cases

### 11.1 Gestione Utenza

#### 11.1.1 Registrazione Gestore (RF_ACC_1)

**Parametro: Nome**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LN] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [PROPERTY_LN_OK] |

**Parametro: Cognome**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LC] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [PROPERTY_LC_OK] |

**Parametro: Email**

Formato: `^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$`

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FE] | 1. Non rispetta il formato o campo vuoto [error]<br>2. Rispetta il formato [PROPERTY_FE_OK] |
| Univocità [UE] | 1. Email già associata a un account [if PROPERTY_FE_OK] [error]<br>2. Email non associata ad alcun account [if PROPERTY_FE_OK] [PROPERTY_UE_OK] |

**Parametro: Password**

Formato: `^(?=.*[A-Z])(?=.*\d).{8,}$`

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FP] | 1. Non rispetta il formato o campo vuoto [error]<br>2. Rispetta il formato [PROPERTY_FP_OK] |

**Parametro: Età**

| Nome categoria | Scelta per la categoria |
|---|---|
| Valore [VE] | 1. Età assente OR Età &lt; 14 OR Età &gt; 120 [error]<br>2. 14 &lt;= Età &lt;= 120 [PROPERTY_VE_OK] |

**Parametro: Ruolo**

| Nome categoria | Scelta per la categoria |
|---|---|
| Scelta ruolo [SR] | 1. Nessun ruolo confermato (onboarding interrotto) [error]<br>2. Ruolo "Gestore del Campo" confermato [PROPERTY_SR_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_1.1_1` | `LN1` | Errato: il nome non rientra nei limiti di lunghezza |
| `TC_1.1_2` | `LN2, LC1` | Errato: il cognome non rientra nei limiti di lunghezza |
| `TC_1.1_3` | `LN2, LC2, FE1` | Errato: l'email non rispetta il formato |
| `TC_1.1_4` | `LN2, LC2, FE2, UE1` | Errato: email già registrata |
| `TC_1.1_5` | `LN2, LC2, FE2, UE2, FP1` | Errato: la password non rispetta il formato |
| `TC_1.1_6` | `LN2, LC2, FE2, UE2, FP2, VE1` | Errato: età non valida |
| `TC_1.1_7` | `LN2, LC2, FE2, UE2, FP2, VE2, SR1` | Errato: onboarding incompleto, ruolo non confermato |
| `TC_1.1_8` | `LN2, LC2, FE2, UE2, FP2, VE2, SR2` | Corretto |

#### 11.1.2 Registrazione Giocatore (RF_ACC_2)

**Parametro: Nome**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LN] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [PROPERTY_LN_OK] |

**Parametro: Cognome**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LC] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [PROPERTY_LC_OK] |

**Parametro: Email**

Formato: `^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$`

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FE] | 1. Non rispetta il formato o campo vuoto [error]<br>2. Rispetta il formato [PROPERTY_FE_OK] |
| Univocità [UE] | 1. Email già associata a un account [if PROPERTY_FE_OK] [error]<br>2. Email non associata ad alcun account [if PROPERTY_FE_OK] [PROPERTY_UE_OK] |

**Parametro: Password**

Formato: `^(?=.*[A-Z])(?=.*\d).{8,}$`

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FP] | 1. Non rispetta il formato o campo vuoto [error]<br>2. Rispetta il formato [PROPERTY_FP_OK] |

**Parametro: Età**

| Nome categoria | Scelta per la categoria |
|---|---|
| Valore [VE] | 1. Età assente OR Età &lt; 14 OR Età &gt; 120 [error]<br>2. 14 &lt;= Età &lt;= 120 [PROPERTY_VE_OK] |

**Parametro: Ruolo**

| Nome categoria | Scelta per la categoria |
|---|---|
| Scelta ruolo [SR] | 1. Nessun ruolo confermato (onboarding interrotto) [error]<br>2. Ruolo "Giocatore" confermato [PROPERTY_SR_OK] |

**Parametro: Ruolo preferito in campo**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [RC] | 1. Nessun ruolo in campo selezionato [error]<br>2. Selezionato uno tra Portiere, Difensore, Centrocampista, Attaccante [PROPERTY_RC_OK] |

**Parametro: Piede dominante**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [PD] | 1. Nessun piede dominante selezionato [error]<br>2. Selezionato uno tra Destro, Sinistro, Ambidestro [PROPERTY_PD_OK] |

**Parametro: Salvataggio Player Card**

| Nome categoria | Scelta per la categoria |
|---|---|
| Completamento onboarding [SPC] | 1. Onboarding interrotto prima del salvataggio della Player Card [if PROPERTY_PD_OK] [error]<br>2. Player Card salvata [if PROPERTY_PD_OK] [PROPERTY_SPC_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_1.2_1` | `LN1` | Errato: il nome non rientra nei limiti di lunghezza |
| `TC_1.2_2` | `LN2, LC1` | Errato: il cognome non rientra nei limiti di lunghezza |
| `TC_1.2_3` | `LN2, LC2, FE1` | Errato: l'email non rispetta il formato |
| `TC_1.2_4` | `LN2, LC2, FE2, UE1` | Errato: email già registrata |
| `TC_1.2_5` | `LN2, LC2, FE2, UE2, FP1` | Errato: la password non rispetta il formato |
| `TC_1.2_6` | `LN2, LC2, FE2, UE2, FP2, VE1` | Errato: età non valida |
| `TC_1.2_7` | `LN2, LC2, FE2, UE2, FP2, VE2, SR1` | Errato: onboarding incompleto, ruolo non confermato |
| `TC_1.2_8` | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC1` | Errato: ruolo preferito in campo non selezionato |
| `TC_1.2_9` | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD1` | Errato: piede dominante non selezionato |
| `TC_1.2_10` | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD2, SPC1` | Errato: onboarding incompleto, Player Card non salvata |
| `TC_1.2_11` | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD2, SPC2` | Corretto |

#### 11.1.3 Autenticazione (RF_ACC_3)

**Parametro: Operazione**

| Nome categoria | Scelta per la categoria |
|---|---|
| Tipo operazione [OP] | 1. Login [PROPERTY_LOGIN]<br>2. Logout da utente autenticato [PROPERTY_LOGOUT] |

**Parametro: Email**

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FE] | 1. Non rispetta il formato o campo vuoto [if PROPERTY_LOGIN] [error]<br>2. Rispetta il formato [if PROPERTY_LOGIN] [PROPERTY_FE_OK] |
| Registrazione [RE] | 1. Nessun account associato all'email [if PROPERTY_FE_OK] [error]<br>2. Email associata a un account [if PROPERTY_FE_OK] [PROPERTY_RE_OK] |

**Parametro: Password**

| Nome categoria | Scelta per la categoria |
|---|---|
| Corrispondenza [CP] | 1. Non corrisponde alla password dell'account o campo vuoto [if PROPERTY_RE_OK] [error]<br>2. Corrisponde alla password dell'account [if PROPERTY_RE_OK] [PROPERTY_CP_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_1.3_1` | `OP1, FE1` | Errato: l'email non rispetta il formato |
| `TC_1.3_2` | `OP1, FE2, RE1` | Errato: credenziali non valide |
| `TC_1.3_3` | `OP1, FE2, RE2, CP1` | Errato: credenziali non valide |
| `TC_1.3_4` | `OP1, FE2, RE2, CP2` | Corretto |
| `TC_1.3_5` | `OP2` | Corretto |

### 11.2 Gestione Leghe e Inviti

#### 11.2.1 Creazione e gestione lega (RF_LEG_1)

**Parametro: Nome Lega**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LNL] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [PROPERTY_LNL_OK] |
| Univocità [UNL] | 1. Nome già presente a sistema [if PROPERTY_LNL_OK] [error]<br>2. Nome non presente a sistema [if PROPERTY_LNL_OK] [PROPERTY_UNL_OK] |

**Parametro: Tipologia di Match**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [STM] | 1. Tipologia non selezionata o non ammessa [error]<br>2. Tipologia ammessa selezionata (5vs5–11vs11) [PROPERTY_STM_OK] |

**Parametro: Livello di Privacy**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [SLP] | 1. Livello di privacy non selezionato [error]<br>2. Lega privata selezionata [PROPERTY_SLP_OK]<br>3. Lega pubblica selezionata (visibile nella ricerca, accesso diretto) [PROPERTY_SLP_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_2.1_1` | `LNL1` | Errato: Lunghezza nome lega non rientra nei limiti |
| `TC_2.1_2` | `LNL2, UNL1` | Errato: Nome lega già in uso nel sistema |
| `TC_2.1_3` | `LNL2, UNL2, STM1` | Errato: Tipologia di match non selezionata o non valida |
| `TC_2.1_4` | `LNL2, UNL2, STM2, SLP1` | Errato: Livello di privacy non selezionato |
| `TC_2.1_5` | `LNL2, UNL2, STM2, SLP2` | Corretto |
| `TC_2.1_6` | `LNL2, UNL2, STM2, SLP3` | Corretto |

##### Modifica dettagli lega (RF_LEG_1)

**Parametro: Permessi di modifica**

| Nome categoria | Scelta per la categoria |
|---|---|
| Autorizzazione [AUM] | 1. Utente non amministratore della lega [error]<br>2. Utente amministratore della lega [PROPERTY_AUM_OK] |

**Parametro: Nuovo nome della lega**

| Nome categoria | Scelta per la categoria |
|---|---|
| Lunghezza [LNM] | 1. Lunghezza &lt;= 0 OR Lunghezza &gt; 30 [if PROPERTY_AUM_OK] [error]<br>2. 0 &lt; Lunghezza &lt;= 30 [if PROPERTY_AUM_OK] [PROPERTY_LNM_OK] |
| Univocità [UNM] | 1. Nome già usato da un'altra lega [if PROPERTY_LNM_OK] [error]<br>2. Nome non presente a sistema [if PROPERTY_LNM_OK] [PROPERTY_UNM_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_2.1_7` | `AUM1` | Errato: utente non autorizzato a modificare la lega |
| `TC_2.1_8` | `AUM2, LNM1` | Errato: lunghezza nome lega non rientra nei limiti |
| `TC_2.1_9` | `AUM2, LNM2, UNM1` | Errato: nome lega già in uso nel sistema |
| `TC_2.1_10` | `AUM2, LNM2, UNM2` | Corretto |

#### 11.2.2 Generatore e gestione inviti (RF_LEG_2)

**Parametro: Azione Invito**

| Nome categoria | Scelta per la categoria |
|---|---|
| Tipo Operazione [TOI] | 1. Generazione e condivisione invito (lato Amministratore) [PROPERTY_GEN]<br>2. Adesione tramite inserimento manuale codice d'invito [PROPERTY_MA_COD]<br>3. Adesione tramite link d'invito [PROPERTY_MA_LINK]<br>4. Adesione diretta a lega pubblica [PROPERTY_MA_PUB] |

**Parametro: Stato Lega / Permessi Operazione**

| Nome categoria | Scelta per la categoria |
|---|---|
| Autorizzazione [AUT] | 1. Utente non autorizzato (non amministratore della lega) [if PROPERTY_GEN] [error]<br>2. Utente amministratore della lega [if PROPERTY_GEN] [PROPERTY_GEN_OK] |

**Parametro: Codice d'invito (inserimento manuale)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato [FCI] | 1. Formato non valido (non da 6 a 8 caratteri alfanumerici) o campo vuoto [if PROPERTY_MA_COD] [error]<br>2. Formato alfanumerico valido, da 6 a 8 caratteri [if PROPERTY_MA_COD] [PROPERTY_FCI_OK] |

**Parametro: Validità e scadenza invito (Codice / Link)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Validità Codice [VCI] | 1. Codice inesistente o scaduto [if PROPERTY_FCI_OK] [error]<br>2. Codice esistente e non scaduto [if PROPERTY_FCI_OK] [PROPERTY_VCI_OK] |
| Validità Link [VLI] | 1. Link inesistente o scaduto [if PROPERTY_MA_LINK] [error]<br>2. Link esistente e non scaduto [if PROPERTY_MA_LINK] [PROPERTY_VLI_OK] |

**Parametro: Stato iscrizione del Giocatore**

| Nome categoria | Scelta per la categoria |
|---|---|
| Appartenenza da Codice [APC] | 1. Giocatore già membro della lega [if PROPERTY_VCI_OK] [error]<br>2. Giocatore non ancora membro della lega [if PROPERTY_VCI_OK] [PROPERTY_APC_OK] |
| Appartenenza da Link [APL] | 1. Giocatore già membro della lega [if PROPERTY_VLI_OK] [error]<br>2. Giocatore non ancora membro della lega [if PROPERTY_VLI_OK] [PROPERTY_APL_OK] |
| Appartenenza Lega Pubblica [APP] | 1. Giocatore già membro della lega [if PROPERTY_MA_PUB] [error]<br>2. Giocatore non ancora membro della lega [if PROPERTY_MA_PUB] [PROPERTY_APP_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_2.2_1` | `TOI1, AUT1` | Errato: Utente non autorizzato a generare inviti per la lega |
| `TC_2.2_2` | `TOI1, AUT2` | Corretto |
| `TC_2.2_3` | `TOI2, FCI1` | Errato: Formato codice d'invito non valido o vuoto |
| `TC_2.2_4` | `TOI2, FCI2, VCI1` | Errato: Codice d'invito inesistente o scaduto |
| `TC_2.2_5` | `TOI2, FCI2, VCI2, APC1` | Errato: Il giocatore è già membro della lega |
| `TC_2.2_6` | `TOI2, FCI2, VCI2, APC2` | Corretto |
| `TC_2.2_7` | `TOI3, VLI1` | Errato: Link d'invito inesistente o scaduto |
| `TC_2.2_8` | `TOI3, VLI2, APL1` | Errato: Il giocatore è già membro della lega |
| `TC_2.2_9` | `TOI3, VLI2, APL2` | Corretto |
| `TC_2.2_10` | `TOI4, APP1` | Errato: Il giocatore è già membro della lega pubblica |
| `TC_2.2_11` | `TOI4, APP2` | Corretto |

### 11.3 Gestione Partite e RSVP

#### 11.3.1 Creazione partita (RF_PAR_1)

**Parametro: Data e ora partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Validità temporale [DT] | 1. Data e ora future valide [PROPERTY_DT_OK]<br>2. Data/ora nel passato o troppo ravvicinata [error]<br>3. Campo vuoto o formato non valido [error] |

**Parametro: Struttura sportiva (Campo)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [SC] | 1. Campo esistente selezionato [PROPERTY_SC_OK]<br>2. Campo non selezionato [error] |

**Parametro: Tipologia partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Formato incontro [TP] | 1. Tipologia valida selezionata (es. 5vs5, 7vs7, 11vs11) [PROPERTY_TP_OK]<br>2. Tipologia non selezionata [error] |

**Parametro: Numero partecipanti**

| Nome categoria | Scelta per la categoria |
|---|---|
| Intervallo capienza [NP] | 1. Numero valido coerente con la tipologia (es. 10 per 5vs5) [if PROPERTY_TP_OK] [PROPERTY_NP_OK]<br>2. Numero non valido (zero, dispari o fuori intervallo) [if PROPERTY_TP_OK] [error] |

**Parametro: Privacy partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Visibilità [PR] | 1. Pubblica [PROPERTY_PR_OK]<br>2. Privata (lega) [PROPERTY_PR_OK] |

**Parametro: Disponibilità slot campo**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato calendario struttura [DC] | 1. Slot orario libero presso la struttura selezionata [PROPERTY_DC_OK]<br>2. Slot già occupato o struttura non disponibile [error] |

**Parametro: Connessione al server**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato rete/backend [CN] | 1. Connessione attiva [PROPERTY_CN_OK]<br>2. Errore di connessione al server durante la conferma [error] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_3.1_1` | `DT2` | Errato: data o ora della partita non valida |
| `TC_3.1_2` | `DT3` | Errato: data o ora mancante o in formato errato |
| `TC_3.1_3` | `DT1, SC2` | Errato: struttura sportiva non selezionata |
| `TC_3.1_4` | `DT1, SC1, TP1, NP2` | Errato: numero di partecipanti non valido |
| `TC_3.1_5` | `DT1, SC1, TP2` | Errato: tipologia di partita non selezionata |
| `TC_3.1_6` | `DT1, SC1, TP1, NP1, PR1, DC2` | Errato: slot orario non disponibile presso il campo selezionato |
| `TC_3.1_7` | `DT1, SC1, TP1, NP1, PR1, DC1, CN2` | Errato: errore di connessione durante il salvataggio della partita |
| `TC_3.1_8` | `DT1, SC1, TP1, NP1, PR1, DC1, CN1` | Corretto |
| `TC_3.1_9` | `DT1, SC1, TP1, NP1, PR2, DC1, CN1` | Corretto |

#### 11.3.2 Gestione RSVP (RF_PAR_2)

**Parametro: Azione RSVP del Giocatore**

| Nome categoria | Scelta per la categoria |
|---|---|
| Tipo risposta [AR] | 1. Conferma presenza (giocatore non ancora iscritto) [PROPERTY_AR_OK]<br>2. Ritiro presenza / Declina (giocatore già iscritto) [PROPERTY_AR_RIT]<br>3. Conferma duplicata (giocatore già iscritto) [error] |

**Parametro: Stato della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Ciclo di vita evento [SP] | 1. Aperta (iscrizioni attive) [PROPERTY_SP_OK]<br>2. Completa (numero di partecipanti raggiunto) [PROPERTY_SP_PIENA]<br>3. Confermata, Conclusa o Annullata [error] |

**Parametro: Disponibilità posti**

| Nome categoria | Scelta per la categoria |
|---|---|
| Capienza residua [DP] | 1. Più posti disponibili (posti_liberi &gt; 1) [if PROPERTY_SP_OK]<br>2. Ultimo posto disponibile (posti_liberi = 1, limite) [if PROPERTY_SP_OK] [PROPERTY_DP_OK]<br>3. Partita al completo (posti_liberi = 0): una nuova conferma è rifiutata, il ritiro è ammesso [if PROPERTY_SP_PIENA] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_3.2_1` | `AR3` | Errato: partecipazione già confermata dall’utente per questa partita |
| `TC_3.2_2` | `AR1, SP3` | Errato: impossibile aggiornare l’RSVP per una partita non aperta |
| `TC_3.2_3` | `AR1, SP2, DP3` | Errato: posti esauriti per la partita selezionata |
| `TC_3.2_4` | `AR1, SP1, DP2` | Corretto |
| `TC_3.2_5` | `AR2, SP1, DP1` | Corretto |
| `TC_3.2_6` | `AR2, SP2, DP3` | Corretto |

#### 11.3.3 Annullamento partita (RF_PAR_3)

**Parametro: Richiesta di annullamento**

| Nome categoria | Scelta per la categoria |
|---|---|
| Conferma azione [RA] | 1. Conferma esplicita dell’annullamento [PROPERTY_RA_OK] |

**Parametro: Ruolo dell’utente**

| Nome categoria | Scelta per la categoria |
|---|---|
| Autorizzazione [RU] | 1. Giocatore Organizzatore della partita [PROPERTY_RU_OK]<br>2. Giocatore non organizzatore [error] |

**Parametro: Stato della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Ciclo di vita evento [SA] | 1. Aperta [if PROPERTY_RU_OK] [PROPERTY_SA_OK]<br>2. Completa o Confermata [if PROPERTY_RU_OK] [PROPERTY_SA_OK] [PROPERTY_SA_PAG]<br>3. Annullata o Conclusa [if PROPERTY_RU_OK] [error] |

**Parametro: Tempistica richiesta**

| Nome categoria | Scelta per la categoria |
|---|---|
| Finestra di annullamento [TM] | 1. Entro il tempo limite prestabilito [if PROPERTY_SA_OK] [PROPERTY_TM_OK]<br>2. Oltre il tempo limite prestabilito [if PROPERTY_SA_OK] [error] |

**Parametro: Quote già versate**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato pagamenti iscritti [QV] | 1. Nessuna quota versata [if PROPERTY_TM_OK]<br>2. Una o più quote già versate [if PROPERTY_SA_PAG] [if PROPERTY_TM_OK] [PROPERTY_QV_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_3.3_1` | `RA1, RU2` | Errato: utente non autorizzato ad annullare la partita |
| `TC_3.3_2` | `RA1, RU1, SA3` | Errato: impossibile annullare una partita già annullata o conclusa |
| `TC_3.3_3` | `RA1, RU1, SA1, TM2` | Errato: tempo limite per l’annullamento scaduto |
| `TC_3.3_4` | `RA1, RU1, SA2, TM1, QV2` | Corretto |
| `TC_3.3_5` | `RA1, RU1, SA1, TM1, QV1` | Corretto |

### 11.4 Gestione Voto MVP e Notifiche

#### 11.4.1 Voto MVP (RF_POS_1)

**Parametro: Connessione all’apertura del dettaglio partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato rete all’accesso [CA] | 1. Errore di connessione durante l’accesso al dettaglio [error]<br>2. Connessione attiva [PROPERTY_CA_OK] |

**Parametro: Stato della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Ciclo di vita evento [SPM] | 1. Partita non nello stato "Conclusa" [if PROPERTY_CA_OK] [error]<br>2. Partita nello stato "Conclusa" [if PROPERTY_CA_OK] [PROPERTY_SPM_OK] |

**Parametro: Utente votante**

| Nome categoria | Scelta per la categoria |
|---|---|
| Partecipazione alla partita [PU] | 1. Giocatore che non ha partecipato alla partita [if PROPERTY_SPM_OK] [error]<br>2. Giocatore partecipante alla partita [if PROPERTY_SPM_OK] [PROPERTY_PU_OK] |

**Parametro: Termine della votazione**

| Nome categoria | Scelta per la categoria |
|---|---|
| Finestra di votazione [FV] | 1. Votazione chiusa [if PROPERTY_PU_OK] [error]<br>2. Votazione aperta [if PROPERTY_PU_OK] [PROPERTY_FV_OK] |

**Parametro: Voto del giocatore**

| Nome categoria | Scelta per la categoria |
|---|---|
| Voto già espresso [VP] | 1. Voto già espresso per la stessa partita [if PROPERTY_FV_OK] [error]<br>2. Nessun voto ancora espresso [if PROPERTY_FV_OK] [PROPERTY_VP_OK] |

**Parametro: Giocatore da votare**

| Nome categoria | Scelta per la categoria |
|---|---|
| Selezione [GS] | 1. Nessun giocatore selezionato [if PROPERTY_VP_OK] [error]<br>2. Il votante stesso [if PROPERTY_VP_OK] [error]<br>3. Un giocatore che non ha partecipato alla partita [if PROPERTY_VP_OK] [error]<br>4. Un altro partecipante della partita [if PROPERTY_VP_OK] [PROPERTY_GS_OK] |

**Parametro: Connessione alla conferma del voto**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato rete alla conferma [CC] | 1. Errore di connessione durante la conferma [if PROPERTY_GS_OK] [error]<br>2. Connessione attiva [if PROPERTY_GS_OK] [PROPERTY_CC_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_4.1_1` | `CA1` | Errato: errore di connessione durante l’accesso al dettaglio della partita |
| `TC_4.1_2` | `CA2, SPM1` | Errato: la partita non è conclusa |
| `TC_4.1_3` | `CA2, SPM2, PU1` | Errato: il giocatore non ha partecipato alla partita |
| `TC_4.1_4` | `CA2, SPM2, PU2, FV1` | Errato: votazione chiusa |
| `TC_4.1_5` | `CA2, SPM2, PU2, FV2, VP1` | Errato: voto già espresso per questa partita |
| `TC_4.1_6` | `CA2, SPM2, PU2, FV2, VP2, GS1` | Errato: nessun giocatore selezionato |
| `TC_4.1_7` | `CA2, SPM2, PU2, FV2, VP2, GS2` | Errato: non è possibile votare sé stessi |
| `TC_4.1_8` | `CA2, SPM2, PU2, FV2, VP2, GS3` | Errato: il giocatore selezionato non ha partecipato alla partita |
| `TC_4.1_9` | `CA2, SPM2, PU2, FV2, VP2, GS4, CC1` | Errato: errore di connessione durante la conferma del voto |
| `TC_4.1_10` | `CA2, SPM2, PU2, FV2, VP2, GS4, CC2` | Corretto |

### 11.5 Gestione Strutture e Pagamenti

#### 11.5.1 Pagamento quota (RF_PAG_1)

**Parametro: Stato della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato Partita [SPP] | 1. Stato != "Completa" (es. Aperta o Annullata) [error]<br>2. Stato == "Completa" [PROPERTY_SPP_OK] |

**Parametro: Stato della quota del giocatore**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato Quota [SQG] | 1. Quota già versata o giocatore non iscritto [if PROPERTY_SPP_OK] [error]<br>2. Quota non ancora versata [if PROPERTY_SPP_OK] [PROPERTY_SQG_OK] |

**Parametro: Termine di versamento**

| Nome categoria | Scelta per la categoria |
|---|---|
| Validità Termine [VTP] | 1. DataOraCorrente &gt; TermineVersamento (scaduto) [if PROPERTY_SPP_OK] [if PROPERTY_SQG_OK] [error]<br>2. DataOraCorrente &lt;= TermineVersamento (valido) [if PROPERTY_SPP_OK] [if PROPERTY_SQG_OK] [PROPERTY_VTP_OK] |

**Parametro: Conferma riepilogo pagamento**

| Nome categoria | Scelta per la categoria |
|---|---|
| Conferma Operazione [COP] | 1. Giocatore annulla dal riepilogo senza procedere [if PROPERTY_VTP_OK] [error]<br>2. Giocatore conferma il pagamento [if PROPERTY_VTP_OK] [PROPERTY_COP_OK] |

**Parametro: Esito fornitore esterno (Stripe Connect)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Esito Transazione [ETP] | 1. Pagamento rifiutato dal fornitore esterno [if PROPERTY_COP_OK] [error]<br>2. Esito non pervenuto / interruzione comunicazione [if PROPERTY_COP_OK] [error]<br>3. Pagamento autorizzato e confermato [if PROPERTY_COP_OK] [PROPERTY_ETP_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_5.1_1` | `SPP1` | Errato: la partita non si trova nello stato Completa |
| `TC_5.1_2` | `SPP2, SQG1` | Errato: quota già versata o giocatore non iscritto alla partita |
| `TC_5.1_3` | `SPP2, SQG2, VTP1` | Errato: termine per il versamento della quota scaduto |
| `TC_5.1_4` | `SPP2, SQG2, VTP2, COP1` | Errato: operazione di pagamento annullata dal giocatore |
| `TC_5.1_5` | `SPP2, SQG2, VTP2, COP2, ETP1` | Errato: pagamento rifiutato dal fornitore esterno |
| `TC_5.1_6` | `SPP2, SQG2, VTP2, COP2, ETP2` | Errato: esito del pagamento non pervenuto dal fornitore esterno |
| `TC_5.1_7` | `SPP2, SQG2, VTP2, COP2, ETP3` | Corretto |

#### 11.5.2 Ricezione pagamento campo (RF_PAG_2)

**Parametro: Completezza quote della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato Quote Partita [SQP] | 1. Quote versate &lt; Numero partecipanti (quote ancora mancanti) [error]<br>2. Quote versate == Numero partecipanti (tutte le quote versate) [PROPERTY_SQP_OK] |

**Parametro: Account pagamento Gestore (Stripe Connect)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Stato Account Gestore [SAG] | 1. Account pagamento del Gestore non collegato o non abilitato [if PROPERTY_SQP_OK] [error]<br>2. Account pagamento del Gestore collegato e valido [if PROPERTY_SQP_OK] [PROPERTY_SAG_OK] |

**Parametro: Esito accredito fornitore esterno (Stripe Connect)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Esito Accredito [EAC] | 1. Errore di comunicazione o accredito rifiutato dal fornitore esterno [if PROPERTY_SAG_OK] [error]<br>2. Accredito disposto con successo al netto della commissione [if PROPERTY_SAG_OK] [PROPERTY_EAC_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_5.2_1` | `SQP1` | Errato: non tutte le quote della partita risultano versate |
| `TC_5.2_2` | `SQP2, SAG1` | Errato: account di pagamento del Gestore non collegato o non abilitato |
| `TC_5.2_3` | `SQP2, SAG2, EAC1` | Errato: errore di comunicazione o accredito rifiutato dal fornitore esterno |
| `TC_5.2_4` | `SQP2, SAG2, EAC2` | Corretto |

#### 11.5.3 Rimborso quote (RF_PAG_3)

**Parametro: Condizione di annullamento della partita**

| Nome categoria | Scelta per la categoria |
|---|---|
| Causa Annullamento [CAP] | 1. Partita non annullata o richiesta oltre il tempo limite [error]<br>2. Partita annullata (dall'organizzatore entro il termine o per scadenza pagamento con quote mancanti) [PROPERTY_CAP_OK] |

**Parametro: Presenza di quote versate**

| Nome categoria | Scelta per la categoria |
|---|---|
| Presenza Quote Versate [PQV] | 1. Nessuna quota versata presente per la partita (0 quote pagate) [if PROPERTY_CAP_OK] [error]<br>2. Almeno una quota versata e non ancora rimborsata [if PROPERTY_CAP_OK] [PROPERTY_PQV_OK] |

**Parametro: Esito rimborso fornitore esterno (Stripe Connect)**

| Nome categoria | Scelta per la categoria |
|---|---|
| Esito Rimborso [ERM] | 1. Errore di comunicazione o rimborso rifiutato dal fornitore esterno [if PROPERTY_PQV_OK] [error]<br>2. Rimborso disposto con successo per tutte le quote versate [if PROPERTY_PQV_OK] [PROPERTY_ERM_OK] |

| Test case ID | Test frame | Esito |
|---|---|---|
| `TC_5.3_1` | `CAP1` | Errato: partita non annullata o richiesta oltre il tempo limite |
| `TC_5.3_2` | `CAP2, PQV1` | Errato: nessuna quota versata da rimborsare per la partita |
| `TC_5.3_3` | `CAP2, PQV2, ERM1` | Errato: errore di comunicazione o rimborso rifiutato dal fornitore esterno |
| `TC_5.3_4` | `CAP2, PQV2, ERM2` | Corretto |

### 11.6 Gestione Rete Sociale e Sicurezza

Non sono previsti test case: la gestione non comprende requisiti funzionali ad alta priorità selezionati per il testing (vedi sez. 4).

## 12. Glossario

| Termine | Significato |
|---|---|
| Acceptance testing | Verifica di accettazione svolta con i Project Manager nel ruolo di cliente per validare la conformità del sistema ai requisiti funzionali selezionati. |
| Black-box | Approccio di testing funzionale che verifica il comportamento del sistema in base ai requisiti, osservando ingressi e uscite senza considerare la struttura interna del codice. |
| Branch coverage | Metrica di copertura strutturale che misura la percentuale di rami decisionali (esiti vero/falso delle condizioni) del codice eseguiti dai test. |
| Category Partition | Metodo di testing black-box che individua parametri, condizioni di ambiente, categorie, scelte e vincoli di una funzione per ricavare i test frame. |
| Driver | Componente software ausiliario utilizzato nel testing di integrazione per invocare e pilotare in autonomia i moduli inferiori o le classi Control. |
| Edge Functions | Funzioni lato server eseguite su Supabase per gestire la logica critica del sistema (aggiornamento contatore RSVP, pagamenti, notifiche, email e cancellazione account). |
| Fault / Failure | Fault: difetto presente nel codice o nel sistema. Failure: comportamento osservato del sistema diverso da quello atteso dall'oracolo, causato da un fault. |
| Gestore del Campo | Utente registrato che inserisce e gestisce la propria struttura sportiva (campi, tariffe e disponibilità) e riceve gli accrediti delle quote. |
| Giocatore | Utente registrato che può organizzare e partecipare a partite, unirsi a leghe, versare la propria quota e votare l'MVP. |
| Integration testing | Livello di testing che verifica la corretta collaborazione tra gli strati architetturali (Presentation, Domain, Data) e i servizi esterni (Supabase, Stripe, FCM). |
| Lega | Gruppo di Giocatori, pubblico o privato, dotato di codice o link d'invito, partite, classifica delle statistiche e storico degli incontri. |
| Line coverage | Percentuale delle righe di codice eseguite durante l'esecuzione dei test (soglia minima fissata al 75% nella sezione 5). |
| Mocking | Tecnica utilizzata nel testing di unità per simulare il comportamento di dipendenze esterne (come i Repository) e testare una classe Control in isolamento. |
| MVP | Miglior giocatore della partita (Most Valuable Player), eletto tramite votazione dei partecipanti al termine di un incontro concluso. |
| Onboarding | Procedura guidata di primo accesso successiva alla registrazione che consente all'utente di scegliere in modo definitivo il proprio ruolo (Giocatore o Gestore del Campo) e configurare il profilo o la struttura. |
| Oracolo | Risultato atteso dall'esecuzione di un test case, ricavato dai requisiti e definito prima di eseguire il test. |
| Organizzatore Partita | Giocatore che crea una partita (all'interno o all'esterno di una lega), definendo data, ora, campo, numero di partecipanti, tipologia e privacy, e che può annullarla entro i termini previsti. |
| Overbooking | Situazione di errore in cui il numero di conferme di partecipazione (RSVP) supera la capienza massima prevista per la partita o lo stesso slot viene prenotato più volte. |
| Partita | Evento sportivo organizzato con data, ora, struttura sportiva, numero di partecipanti, tipologia (da 5vs5 a 11vs11) e livello di privacy (pubblica o privata). |
| Pass / Fail | Criterio di valutazione dell'esito di un test: un test case è superato (pass) se l'output coincide con l'oracolo, fallito (fail) se ne differisce. |
| Player Card | Scheda del profilo del Giocatore contenente dati anagrafici, ruolo preferito in campo, piede dominante e statistiche (gol, assist, presenze, MVP). |
| Quota | Importo individuale dovuto da ciascun Giocatore iscritto a una partita per il noleggio del campo, calcolato dividendo la tariffa della struttura per il numero di partecipanti. |
| Repository | Componente del livello Data che incapsula l'accesso e la persistenza dei dati sul database PostgreSQL di Supabase, isolando la logica di dominio. |
| RSVP | Procedura con cui un Giocatore conferma o declina la propria presenza a una partita, aggiornando in tempo reale il numero di posti disponibili. |
| Slot | Intervallo orario prenotabile di un campo presso una struttura sportiva. |
| Stub | Componente software ausiliario utilizzato nel testing di integrazione per simulare moduli o servizi esterni non ancora disponibili o isolati (es. risposte del gateway di pagamento o notifiche). |
| System testing | Livello di testing che verifica l'applicazione completa rispetto ai requisiti funzionali e non funzionali (functional, performance, pilot, acceptance e installation testing). |
| TCS | Test Case Specification: documento che concretizza i test frame del Test Plan specificando pre-condizioni, valori concreti di input e oracolo di ogni test case. |
| Test case | Insieme di dati di input, condizioni di esecuzione e oracolo atteso definito per verificare una specifica funzionalità o condizione dell'unità, del modulo o del sistema. |
| Test di regressione | Riesecuzione dei test case dopo una modifica o correzione del sistema per verificare che non siano stati introdotti nuovi difetti nelle parti esistenti. |
| Test frame | Combinazione di scelte (una per ogni categoria) che identifica univocamente un test case nel metodo Category Partition. |
| TIR | Test Incident Report: documento redatto a seguito dell'esecuzione dei test per segnalare e descrivere i test case falliti e le relative anomalie da investigare. |
| TIRT | Test Incident Report Table: tabella riassuntiva dei risultati ottenuti da ciascun test case a ogni ciclo di esecuzione. |
| TP | Test Plan: documento di pianificazione che definisce ambito, approccio, criteri di pass/fail, sospensione/ripristino, responsabilità e test case del testing. |
| TSR | Test Summary Report: documento conclusivo che riepiloga i risultati complessivi, le metriche di copertura e l'esito finale dell'attività di testing. |
| Unit testing | Livello di testing che verifica in isolamento il comportamento delle singole unità software (le classi Control del livello Domain), simulando i Repository tramite mock. |
