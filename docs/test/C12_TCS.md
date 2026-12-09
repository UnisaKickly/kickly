# Test Case Specification – C12 Kickly

| | |
|---|---|
| **Riferimento** | C12_TCS |
| **Versione** | 0.1 |
| **Data** | 26/11/2026 |
| **Destinatario** | Prof.ssa Filomena Ferrucci, Prof. Fabio Palomba |
| **Presentato da** | Mario Celzo, Renato Mancino |
| **Approvato da** |  |

*404 Team Not Found – C12*

## Revision History

| Data | Versione | Descrizione | Autori |
|---|---|---|---|
| 26/11/2026 | 0.1 | Modello vuoto: struttura della Test Case Specification di Esistere adattata a Kickly, da compilare dal team | RM |
| 29/11/2026 | 0.2 | Aggiunto Test Cases sezione “Gestione Leghe e Inviti” | GKV |
| 29/11/2026 | 0.3 | Controlli e correzioni | SS |
| 30/11/2026 | 0.4 | Revisione: correzione di oracoli e dati di test, aggiunto TC_3.2_5 | SS |
| 30/11/2026 | 0.5 | Popolata la sezione TCS 1.5 Test case di sistema: Gestione Strutture e Pagamenti | PS |
| 30/11/2026 | 0.6 | Aggiunti test case sez. 1.1 Gestione Utenza | FN |

## Team Members

| Nome | Acronimo | Contatto |
|---|---|---|
| Mario Celzo | MC | m.celzo@studenti.unisa.it |
| Renato Mancino | RM | r.mancino10@studenti.unisa.it |
| Francesco Nuzzolo | FN | f.nuzzolo3@studenti.unisa.it |
| Gabriele Karol Vicinanza | GKV | g.vicinanza24@studenti.unisa.it |
| Giuseppe Sarlo | GS | g.sarlo2@studenti.unisa.it |
| Antonio Tolino | AT | antoniotlino04@gmail.com |
| Pietro Senatore | PS | p.senatore32@studenti.unisa.it |
| Simona Sceral | SS | s.sceral@studenti.unisa.it |

## Sommario

- [1. Test Case di sistema](#1-test-case-di-sistema)
  - [1.1 Gestione Utenza](#11-gestione-utenza)
    - [1.1.1 Registrazione Gestore (RF_ACC_1)](#111-registrazione-gestore-rf_acc_1)
    - [1.1.2 Registrazione Giocatore (RF_ACC_2)](#112-registrazione-giocatore-rf_acc_2)
    - [1.1.3 Autenticazione (RF_ACC_3)](#113-autenticazione-rf_acc_3)
  - [1.2 Gestione Leghe e Inviti](#12-gestione-leghe-e-inviti)
    - [1.2.1 Creazione e gestione lega (RF_LEG_1)](#121-creazione-e-gestione-lega-rf_leg_1)
    - [1.2.2 Generatore e gestione inviti (RF_LEG_2)](#122-generatore-e-gestione-inviti-rf_leg_2)
  - [1.3 Gestione Partite e RSVP](#13-gestione-partite-e-rsvp)
    - [1.3.1 Creazione partita (RF_PAR_1)](#131-creazione-partita-rf_par_1)
    - [1.3.2 Gestione RSVP (RF_PAR_2)](#132-gestione-rsvp-rf_par_2)
    - [1.3.3 Annullamento partita (RF_PAR_3)](#133-annullamento-partita-rf_par_3)
  - [1.4 Gestione Voto MVP e Notifiche](#14-gestione-voto-mvp-e-notifiche)
    - [1.4.1 Voto MVP (RF_POS_1)](#141-voto-mvp-rf_pos_1)
  - [1.5 Gestione Strutture e Pagamenti](#15-gestione-strutture-e-pagamenti)
    - [1.5.1 Pagamento quota (RF_PAG_1)](#151-pagamento-quota-rf_pag_1)
    - [1.5.2 Ricezione pagamento campo (RF_PAG_2)](#152-ricezione-pagamento-campo-rf_pag_2)
    - [1.5.3 Rimborso quote (RF_PAG_3)](#153-rimborso-quote-rf_pag_3)

## 1. Test Case di sistema

Per ogni test case del Test Plan (sez. 11) si riportano gli stessi Test case ID e Test frame, con pre-condizione, flusso di eventi con i valori concreti degli input e oracolo. I test case sono raggruppati per gestione e per funzione, nello stesso ordine del Test Plan.

### 1.1 Gestione Utenza

#### 1.1.1 Registrazione Gestore (RF_ACC_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_1` |
| Test frame | `LN1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: (campo lasciato vuoto)<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 34<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: il nome non rientra nei limiti di lunghezza. La registrazione non va a buon fine perché il campo Nome è vuoto (sono ammessi da 1 a 30 caratteri): il sistema non crea l'account, segnala l'errore sul campo Nome e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_2` |
| Test frame | `LN2, LC1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito-Capuano-De-Santis-Rava (31 caratteri)<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 34<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: il cognome non rientra nei limiti di lunghezza. La registrazione non va a buon fine perché il Cognome supera i 30 caratteri ammessi: il sistema non crea l'account, segnala l'errore sul campo Cognome e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_3` |
| Test frame | `LN2, LC2, FE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail (manca il dominio di primo livello)<br>• Password: Arechi2026<br>• Età: 34<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: l'email non rispetta il formato. La registrazione non va a buon fine perché l'email inserita non è un indirizzo valido: il sistema non crea l'account, segnala l'errore sul campo Email e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_4` |
| Test frame | `LN2, LC2, FE2, UE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema esiste già un account associato all'email arechi.gestione@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 34<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: email già registrata. La registrazione non va a buon fine perché all'email inserita è già associato un account: il sistema non crea un nuovo account, mostra l'errore e propone di accedere o di usare un'email diversa (UC_ACC_1, E1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_5` |
| Test frame | `LN2, LC2, FE2, UE2, FP1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email arechi.gestione@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: calcetto (8 caratteri, nessuna maiuscola e nessun numero)<br>• Età: 34<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: la password non rispetta il formato. La registrazione non va a buon fine perché la password non contiene almeno una lettera maiuscola e un numero: il sistema non crea l'account, segnala che la password è debole e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_6` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email arechi.gestione@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 121<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: età non valida. La registrazione non va a buon fine perché l'età inserita è fuori dall'intervallo ammesso (da 14 a 120 anni): il sistema non crea l'account, segnala l'errore sul campo Età e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_7` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email arechi.gestione@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 34<br>• Ruolo: (nessun ruolo confermato)<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente non conferma alcun ruolo e chiude l'applicazione.<br>3. L'utente riapre l'applicazione e accede con l'email arechi.gestione@gmail.com e la password Arechi2026. |
| Oracolo | Errato: onboarding incompleto, ruolo non confermato. L'account viene creato, ma l'onboarding resta incompleto perché il ruolo non è stato scelto: al nuovo accesso il sistema non mostra la dashboard e ripropone la schermata di scelta del ruolo (UC_ACC_1, E3). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.1_8` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR2` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email arechi.gestione@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Luca<br>• Cognome: Esposito<br>• Email: arechi.gestione@gmail.com<br>• Password: Arechi2026<br>• Età: 34<br>• Ruolo: Gestore del Campo<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente seleziona «Gestore del campo» e preme il pulsante «Conferma ruolo». |
| Oracolo | Corretto: il sistema crea l'account, registra in modo definitivo il ruolo Gestore del Campo e reindirizza l'utente alla schermata di configurazione della struttura sportiva (UI_GES_1) (UC_ACC_1, flusso alternativo A1). |

#### 1.1.2 Registrazione Giocatore (RF_ACC_2)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_1` |
| Test frame | `LN1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Mariaimmacolataaddoloratagiusep (31 caratteri)<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: il nome non rientra nei limiti di lunghezza. La registrazione non va a buon fine perché il Nome supera i 30 caratteri ammessi: il sistema non crea l'account, segnala l'errore sul campo Nome e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_2` |
| Test frame | `LN2, LC1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: (campo lasciato vuoto)<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: il cognome non rientra nei limiti di lunghezza. La registrazione non va a buon fine perché il campo Cognome è vuoto (sono ammessi da 1 a 30 caratteri): il sistema non crea l'account, segnala l'errore sul campo Cognome e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_3` |
| Test frame | `LN2, LC2, FE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi.gmail.com (manca il simbolo @)<br>• Password: Kickly2026<br>• Età: 26<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: l'email non rispetta il formato. La registrazione non va a buon fine perché l'email inserita non è un indirizzo valido: il sistema non crea l'account, segnala l'errore sul campo Email e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_4` |
| Test frame | `LN2, LC2, FE2, UE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema esiste già un account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: email già registrata. La registrazione non va a buon fine perché all'email inserita è già associato un account: il sistema non crea un nuovo account, mostra l'errore e propone di accedere o di usare un'email diversa (UC_ACC_1, E1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_5` |
| Test frame | `LN2, LC2, FE2, UE2, FP1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kick26 (6 caratteri)<br>• Età: 26<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: la password non rispetta il formato. La registrazione non va a buon fine perché la password è più corta degli 8 caratteri richiesti: il sistema non crea l'account, segnala che la password è debole e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_6` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 13<br>Azione dell’utente:<br>L'utente preme il pulsante «Crea account». |
| Oracolo | Errato: età non valida. La registrazione non va a buon fine perché l'età inserita è inferiore all'età minima ammessa di 14 anni: il sistema non crea l'account, segnala l'errore sul campo Età e l'utente resta sulla schermata di registrazione (UC_ACC_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_7` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>• Ruolo: (nessun ruolo confermato)<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente non conferma alcun ruolo e chiude l'applicazione.<br>3. L'utente riapre l'applicazione e accede con l'email marco.rossi@gmail.com e la password Kickly2026. |
| Oracolo | Errato: onboarding incompleto, ruolo non confermato. L'account viene creato, ma l'onboarding resta incompleto perché il ruolo non è stato scelto: al nuovo accesso il sistema non mostra la dashboard e ripropone la schermata di scelta del ruolo (UC_ACC_1, E3). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_8` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>• Ruolo: Giocatore<br>• Ruolo preferito in campo: (nessun ruolo selezionato)<br>• Piede dominante: Destro<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente seleziona «Giocatore» e preme il pulsante «Conferma ruolo».<br>3. Nella schermata di configurazione della Player Card (UI_4) l'utente seleziona soltanto il piede dominante «Destro» e prova a premere il pulsante «Salva e inizia». |
| Oracolo | Errato: ruolo preferito in campo non selezionato. La Player Card non viene salvata perché manca il ruolo in campo: il pulsante «Salva e inizia» resta disattivato e l'utente resta sulla schermata di configurazione della Player Card. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_9` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>• Ruolo: Giocatore<br>• Ruolo preferito in campo: Centrocampista<br>• Piede dominante: (nessun piede selezionato)<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente seleziona «Giocatore» e preme il pulsante «Conferma ruolo».<br>3. Nella schermata di configurazione della Player Card (UI_4) l'utente seleziona soltanto il ruolo «Centrocampista» e prova a premere il pulsante «Salva e inizia». |
| Oracolo | Errato: piede dominante non selezionato. La Player Card non viene salvata perché manca il piede dominante: il pulsante «Salva e inizia» resta disattivato e l'utente resta sulla schermata di configurazione della Player Card. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_10` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD2, SPC1` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>• Ruolo: Giocatore<br>• Ruolo preferito in campo: Centrocampista<br>• Piede dominante: Destro<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente seleziona «Giocatore» e preme il pulsante «Conferma ruolo».<br>3. Nella schermata di configurazione della Player Card (UI_4) l'utente seleziona il ruolo «Centrocampista» e il piede dominante «Destro», poi chiude l'applicazione senza premere il pulsante «Salva e inizia».<br>4. L'utente riapre l'applicazione e accede con l'email marco.rossi@gmail.com e la password Kickly2026. |
| Oracolo | Errato: onboarding incompleto, Player Card non salvata. L'account e il ruolo Giocatore risultano registrati, ma la Player Card non è stata salvata: al nuovo accesso il sistema non mostra la dashboard e ripropone la schermata di configurazione della Player Card (UC_ACC_1, E3). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.2_11` |
| Test frame | `LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD2, SPC2` |
| Pre-condizione | L'utente non è registrato, ha connessione attiva e si trova nella schermata di registrazione (UI_2). Nel sistema non esiste alcun account associato all'email marco.rossi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome: Marco<br>• Cognome: Rossi<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>• Età: 26<br>• Ruolo: Giocatore<br>• Ruolo preferito in campo: Centrocampista<br>• Piede dominante: Destro<br>Azioni dell’utente:<br>1. L'utente preme il pulsante «Crea account».<br>2. Nella schermata di scelta del ruolo (UI_3) l'utente seleziona «Giocatore» e preme il pulsante «Conferma ruolo».<br>3. Nella schermata di configurazione della Player Card (UI_4) l'utente seleziona il ruolo «Centrocampista» e il piede dominante «Destro», poi preme il pulsante «Salva e inizia». |
| Oracolo | Corretto: il sistema crea l'account, registra in modo definitivo il ruolo Giocatore, salva la Player Card (Centrocampista, piede destro) e mostra la dashboard con le statistiche iniziali azzerate: 0 gol, 0 assist, 0 presenze, 0 MVP (UC_ACC_1, passo 9). |

#### 1.1.3 Autenticazione (RF_ACC_3)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.3_1` |
| Test frame | `OP1, FE1` |
| Pre-condizione | Nel sistema esiste un account Giocatore con email marco.rossi@gmail.com e password Kickly2026, con onboarding completato. L'utente non è autenticato, ha connessione attiva e si trova nella schermata di accesso (UI_7). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Operazione: Login<br>• Email: marco.rossi@gmail (manca il dominio di primo livello)<br>• Password: Kickly2026<br>Azione dell’utente:<br>L'utente preme il pulsante «Accedi». |
| Oracolo | Errato: l'email non rispetta il formato. L'accesso non va a buon fine perché l'email inserita non è un indirizzo valido: il sistema segnala l'errore sul campo Email e l'utente resta sulla schermata di accesso. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.3_2` |
| Test frame | `OP1, FE2, RE1` |
| Pre-condizione | Nel sistema esiste un account Giocatore con email marco.rossi@gmail.com e password Kickly2026, con onboarding completato. L'utente non è autenticato, ha connessione attiva e si trova nella schermata di accesso (UI_7). Nel sistema non esiste alcun account associato all'email giulia.bianchi@gmail.com. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Operazione: Login<br>• Email: giulia.bianchi@gmail.com<br>• Password: Kickly2026<br>Azione dell’utente:<br>L'utente preme il pulsante «Accedi». |
| Oracolo | Errato: credenziali non valide. L'accesso non va a buon fine perché all'email inserita non è associato alcun account: il sistema mostra un messaggio generico di credenziali non valide, senza indicare quale dato è errato, e l'utente resta sulla schermata di accesso. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.3_3` |
| Test frame | `OP1, FE2, RE2, CP1` |
| Pre-condizione | Nel sistema esiste un account Giocatore con email marco.rossi@gmail.com e password Kickly2026, con onboarding completato. L'utente non è autenticato, ha connessione attiva e si trova nella schermata di accesso (UI_7). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Operazione: Login<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2025 (diversa da quella dell'account)<br>Azione dell’utente:<br>L'utente preme il pulsante «Accedi». |
| Oracolo | Errato: credenziali non valide. L'accesso non va a buon fine perché la password inserita non corrisponde a quella dell'account: il sistema mostra un messaggio generico di credenziali non valide, senza indicare quale dato è errato, e l'utente resta sulla schermata di accesso. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.3_4` |
| Test frame | `OP1, FE2, RE2, CP2` |
| Pre-condizione | Nel sistema esiste un account Giocatore con email marco.rossi@gmail.com e password Kickly2026, con onboarding completato. L'utente non è autenticato, ha connessione attiva e si trova nella schermata di accesso (UI_7). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Operazione: Login<br>• Email: marco.rossi@gmail.com<br>• Password: Kickly2026<br>Azione dell’utente:<br>L'utente preme il pulsante «Accedi». |
| Oracolo | Corretto: il sistema autentica l'utente, avvia la sessione e mostra la dashboard del Giocatore (UI_6). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_1.3_5` |
| Test frame | `OP2` |
| Pre-condizione | L'utente è autenticato come Giocatore con l'account marco.rossi@gmail.com, ha connessione attiva e si trova nella schermata del proprio profilo, da cui raggiunge le impostazioni dell'account. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Operazione: Logout<br>Azione dell’utente:<br>L'utente preme il pulsante di disconnessione (logout) nelle impostazioni dell'account. |
| Oracolo | Corretto: il sistema chiude la sessione, rimuove dal dispositivo il token di sessione salvato e mostra la schermata iniziale (UI_1); riaprendo l'applicazione l'utente deve accedere di nuovo con le proprie credenziali. |

### 1.2 Gestione Leghe e Inviti

#### 1.2.1 Creazione e gestione lega (RF_LEG_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_1` |
| Test frame | `LNL1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva e si trova nella schermata di creazione lega (FormLega). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: (campo lasciato vuoto)<br>• Tipologia di Match: 5vs5<br>• Livello di Privacy: Privata<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma per creare la lega. |
| Oracolo | Errato: Lunghezza nome lega non rientra nei limiti. Il sistema blocca la creazione della lega e mostra un messaggio di errore segnalando che il nome deve contenere tra 1 e 30 caratteri. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_2` |
| Test frame | `LNL2, UNL1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di creazione lega (FormLega) e nel sistema esiste già una lega registrata con nome "Calcetto Giovedì Sera". |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: Calcetto Giovedì Sera<br>• Tipologia di Match: 5vs5<br>• Livello di Privacy: Privata<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma. |
| Oracolo | Errato: Nome lega già in uso nel sistema. Il sistema impedisce la creazione della lega duplicata e mostra un messaggio di errore invitando a scegliere un nome univoco. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_3` |
| Test frame | `LNL2, UNL2, STM1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di creazione lega (FormLega) e il nome "Amici del Calcetto" non è presente nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: Amici del Calcetto<br>• Tipologia di Match: (nessuna tipologia selezionata)<br>• Livello di Privacy: Pubblica<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma. |
| Oracolo | Errato: Tipologia di match non selezionata o non valida. Il sistema blocca la creazione della lega e mostra un messaggio di errore richiedendo la selezione di una tipologia ammessa (da 5vs5 a 11vs11). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_4` |
| Test frame | `LNL2, UNL2, STM2, SLP1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di creazione lega (FormLega) e il nome "Amici del Calcetto" non è presente nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: Amici del Calcetto<br>• Tipologia di Match: 7vs7<br>• Livello di Privacy: (nessun livello selezionato)<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma. |
| Oracolo | Errato: Livello di privacy non selezionato. Il sistema non salva la lega e mostra un messaggio di errore invitando a specificare la visibilità (Pubblica o Privata). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_5` |
| Test frame | `LNL2, UNL2, STM2, SLP2` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di creazione lega (FormLega) e il nome "Amici del Calcetto" non è presente nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: Amici del Calcetto<br>• Tipologia di Match: 5vs5<br>• Livello di Privacy: Privata<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma per creare la lega. |
| Oracolo | Corretto: Il sistema crea la nuova lega "Amici del Calcetto", assegna all'utente creatore il ruolo di Amministratore della lega, genera un codice d'invito univoco e mostra una conferma di avvenuta creazione. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_6` |
| Test frame | `LNL2, UNL2, STM2, SLP3` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di creazione lega (FormLega) e il nome "Calcio Aperto Salerno" non è presente nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Nome Lega: Calcio Aperto Salerno<br>• Tipologia di Match: 7vs7<br>• Livello di Privacy: Pubblica<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma per creare la lega. |
| Oracolo | Corretto: il sistema crea la nuova lega "Calcio Aperto Salerno", assegna all'utente il ruolo di Amministratore, genera un codice d'invito univoco e rende la lega visibile nella ricerca delle leghe pubbliche, con accesso diretto anche senza codice (UC_LEG_1, flusso alternativo A1). |

##### Modifica dettagli lega (RF_LEG_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_7` |
| Test frame | `AUM1` |
| Pre-condizione | L'utente è autenticato come Giocatore membro (non Amministratore) della lega "Amici del Calcetto", ha connessione attiva e si trova nella schermata di dettaglio della lega. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Operazione richiesta: Modifica dei dettagli della lega<br>Azione dell’utente:<br>L'utente cerca il comando di modifica dei dettagli della lega. |
| Oracolo | Errato: utente non autorizzato a modificare la lega. Il comando di modifica non è disponibile e i dettagli della lega restano invariati. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_8` |
| Test frame | `AUM2, LNM1` |
| Pre-condizione | L'utente è autenticato come Amministratore della lega "Amici del Calcetto", ha connessione attiva e si trova nella schermata di modifica dei dettagli della lega. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Nuovo nome: (campo lasciato vuoto)<br>Azione dell’utente:<br>L'Amministratore modifica il nome e preme il pulsante di salvataggio. |
| Oracolo | Errato: lunghezza nome lega non rientra nei limiti. Il sistema non salva la modifica e segnala che il nome deve contenere tra 1 e 30 caratteri. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_9` |
| Test frame | `AUM2, LNM2, UNM1` |
| Pre-condizione | L'utente è autenticato come Amministratore della lega "Amici del Calcetto", ha connessione attiva e si trova nella schermata di modifica dei dettagli della lega. Nel sistema esiste già la lega "Calcetto Giovedì Sera". |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Nuovo nome: Calcetto Giovedì Sera<br>Azione dell’utente:<br>L'Amministratore modifica il nome e preme il pulsante di salvataggio. |
| Oracolo | Errato: nome lega già in uso nel sistema. Il sistema non salva la modifica e invita a scegliere un nome univoco. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.1_10` |
| Test frame | `AUM2, LNM2, UNM2` |
| Pre-condizione | L'utente è autenticato come Amministratore della lega "Amici del Calcetto", ha connessione attiva e si trova nella schermata di modifica dei dettagli della lega. Il nome "Amici del Giovedì" non è presente nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Nuovo nome: Amici del Giovedì<br>Azione dell’utente:<br>L'Amministratore modifica il nome e preme il pulsante di salvataggio. |
| Oracolo | Corretto: il sistema salva il nuovo nome "Amici del Giovedì", aggiorna la dashboard della lega e mostra un messaggio di conferma. |

#### 1.2.2 Generatore e gestione inviti (RF_LEG_2)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_1` |
| Test frame | `TOI1, AUT1` |
| Pre-condizione | L'utente è autenticato come semplice Giocatore membro (non Amministratore) della lega "Amici del Calcetto" e ha connessione attiva. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Operazione richiesta: Generazione codice/link d'invito<br>Azione dell’utente:<br>L'utente tenta di accedere alla funzione di generazione o rigenerazione dell'invito per la lega pur non possedendo i privilegi di Amministratore. |
| Oracolo | Errato: Utente non autorizzato a generare inviti per la lega. Il sistema nega l'operazione, non genera alcun codice o link di invito e segnala l'assenza dei permessi di Amministratore. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_2` |
| Test frame | `TOI1, AUT2` |
| Pre-condizione | L'utente è autenticato come Amministratore della lega "Amici del Calcetto", si trova nella sezione di gestione inviti della lega e ha connessione attiva. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Lega di riferimento: Amici del Calcetto<br>• Operazione richiesta: Generazione codice/link d'invito<br>Azione dell’utente:<br>L'Amministratore preme il pulsante per generare un nuovo codice e link di invito condivisibile. |
| Oracolo | Corretto: Il sistema genera un codice alfanumerico univoco e il relativo link d'invito associati alla lega "Amici del Calcetto", rendendoli disponibili per la copia e la condivisione. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_3` |
| Test frame | `TOI2, FCI1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva e si trova nella schermata di adesione tramite codice d'invito. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Inserimento manuale codice d'invito<br>• Codice d'invito: @@@ (formato non alfanumerico)<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma adesione. |
| Oracolo | Errato: Formato codice d'invito non valido o vuoto. Il sistema blocca la richiesta prima della verifica su server e mostra un messaggio di errore segnalando che il formato del codice non è valido. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_4` |
| Test frame | `TOI2, FCI2, VCI1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, si trova nella schermata di adesione tramite codice e il codice "KCK9Z9Z9" risulta inesistente o scaduto nel sistema. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Inserimento manuale codice d'invito<br>• Codice d'invito: KCK9Z9Z9<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma. |
| Oracolo | Errato: Codice d'invito inesistente o scaduto. Il sistema non associa il giocatore ad alcuna lega e mostra un messaggio di errore informando che il codice inserito non è valido o è scaduto. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_5` |
| Test frame | `TOI2, FCI2, VCI2, APC1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, possiede il codice attivo "KCK2A2B2" relativo alla lega "Amici del Calcetto", ma risulta già iscritto come membro della stessa lega. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Inserimento manuale codice d'invito<br>• Codice d'invito: KCK2A2B2<br>Azione dell’utente:<br>L'utente preme il pulsante di conferma. |
| Oracolo | Errato: Il giocatore è già membro della lega. Il sistema evita l'iscrizione duplicata e mostra un avviso informando l'utente che appartiene già alla lega "Amici del Calcetto". |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_6` |
| Test frame | `TOI2, FCI2, VCI2, APC2` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, non è ancora membro della lega "Amici del Calcetto" e inserisce il codice di invito valido "KCK2A2B2". |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Inserimento manuale codice d'invito<br>• Codice d'invito: KCK2A2B2<br>Azione dell’utente:<br>L'utente preme il pulsante per unirsi alla lega. |
| Oracolo | Corretto: Il sistema registra l'adesione del Giocatore alla lega "Amici del Calcetto", aggiorna l'elenco dei membri e mostra la schermata della lega con messaggio di conferma. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_7` |
| Test frame | `TOI3, VLI1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva e apre un link d'invito revocato o scaduto (https://kickly.app/invite/expired99). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Accesso tramite link d'invito<br>• Link d'invito: https://kickly.app/invite/expired99<br>Azione dell’utente:<br>L'utente seleziona il link d'invito scaduto e conferma l'apertura nell'applicazione. |
| Oracolo | Errato: Link d'invito inesistente o scaduto. Il sistema blocca l'accesso alla lega e mostra una schermata/messaggio di errore indicando che il link di invito non è più valido. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_8` |
| Test frame | `TOI3, VLI2, APL1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, è già membro della lega "Amici del Calcetto" e apre il relativo link d'invito attivo (https://kickly.app/invite/KCK2A2B2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Accesso tramite link d'invito<br>• Link d'invito: https://kickly.app/invite/KCK2A2B2<br>Azione dell’utente:<br>L'utente apre il link d'invito valido e conferma l'adesione alla lega. |
| Oracolo | Errato: Il giocatore è già membro della lega. Il sistema non crea una doppia appartenenza e notifica all'utente che risulta già iscritto alla lega "Amici del Calcetto". |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_9` |
| Test frame | `TOI3, VLI2, APL2` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, non è ancora membro della lega "Amici del Calcetto" e apre il relativo link d'invito attivo (https://kickly.app/invite/KCK2A2B2). |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Accesso tramite link d'invito<br>• Link d'invito: https://kickly.app/invite/KCK2A2B2<br>Azione dell’utente:<br>L'utente apre il link d'invito e conferma l'ingresso nella lega. |
| Oracolo | Corretto: Il sistema aggiunge il Giocatore ai membri della lega "Amici del Calcetto" e visualizza la conferma di avvenuta iscrizione. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_10` |
| Test frame | `TOI4, APP1` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva e visualizza nell'elenco delle leghe pubbliche la lega "Torneo Domenica Salerno", di cui è già membro. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Accesso diretto a lega pubblica<br>• Lega pubblica selezionata: Torneo Domenica Salerno<br>Azione dell’utente:<br>L'utente tenta di eseguire nuovamente l'azione di iscrizione sulla lega pubblica a cui appartiene già. |
| Oracolo | Errato: Il giocatore è già membro della lega pubblica. Il sistema impedisce la doppia iscrizione e informa l'utente che fa già parte della lega "Torneo Domenica Salerno". |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_2.2_11` |
| Test frame | `TOI4, APP2` |
| Pre-condizione | L'utente è autenticato come Giocatore, ha connessione attiva, visualizza nell'elenco delle leghe pubbliche la lega "Torneo Domenica Salerno" (visibilità Pubblica) e non ne è ancora membro. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Modalità di adesione: Accesso diretto a lega pubblica<br>• Lega pubblica selezionata: Torneo Domenica Salerno<br>Azione dell’utente:<br>L'utente seleziona la lega pubblica e preme il pulsante "Unisciti alla lega". |
| Oracolo | Corretto: Il sistema iscrive immediatamente il Giocatore alla lega pubblica "Torneo Domenica Salerno" e aggiorna la lista dei partecipanti con esito positivo. |

### 1.3 Gestione Partite e RSVP

#### 1.3.1 Creazione partita (RF_PAR_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_1` |
| Test frame | `DT2` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e il Campo Milone Sarno ha lo slot orario libero. |
| Nota di eseguibilità GUI | Non riproducibile dalla GUI aggiornata: `ORARI LIBERI` mostra solo slot futuri e liberi, quindi per una data passata non è possibile selezionare un orario. L’oracolo resta verificato a livello di dominio da `GestionePartitaControl`. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 10/11/2026 19:00 (data passata rispetto alla data corrente)<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente compila i campi e preme il pulsante per procedere alla creazione della partita. |
| Oracolo | Errato: data o ora della partita non valida. Il sistema blocca la creazione della partita, non prenota alcuno slot e mostra un messaggio di errore invitando a selezionare una data e un orario futuri validi. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_2` |
| Test frame | `DT3` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e la struttura sportiva Campo Milone Sarno è selezionabile. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: (campo lasciato vuoto)<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente lascia vuoto il campo data/ora, compila gli altri parametri e preme il pulsante per procedere alla creazione della partita. |
| Oracolo | Errato: data o ora mancante o in formato errato. Il sistema impedisce il salvataggio dell’evento e segnala l’obbligatorietà di inserire data e ora valide. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_3` |
| Test frame | `DT1, SC2` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita) e ha connessione attiva. |
| Nota di eseguibilità GUI | Selezionare `GIORNO` senza scegliere un campo; senza campo non viene mostrato `ORARI LIBERI`. Premendo «Crea partita» il form mostra direttamente «Seleziona un campo.». |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Giorno: 15/12/2026<br>• Orario: non selezionabile senza un campo<br>• Campo: Nessuno (struttura sportiva non selezionata)<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente seleziona il giorno, lascia il campo non selezionato e preme il pulsante per procedere alla creazione della partita. |
| Oracolo | Errato: struttura sportiva non selezionata. Il sistema non crea la partita e mostra un messaggio di errore richiedendo la selezione di un campo valido. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_4` |
| Test frame | `DT1, SC1, TP1, NP2` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e la struttura sportiva Campo Milone Sarno ha lo slot orario libero. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 15/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 0 (valore non valido )<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente inserisce un numero di partecipanti non valido e preme il pulsante per procedere alla creazione della partita. |
| Oracolo | Errato: numero di partecipanti non valido. Il sistema blocca la procedura e richiede un numero di partecipanti positivo e coerente con la tipologia selezionata. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_5` |
| Test frame | `DT1, SC1, TP2` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e la struttura sportiva Campo Milone Sarno ha lo slot orario libero. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 15/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: Nessuna (non selezionata)<br>• Numero partecipanti: 10 (non verificabile senza tipologia)<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L'utente lascia la tipologia della partita non selezionata, compila correttamente gli altri campi e preme il pulsante per procedere alla creazione della partita. |
| Oracolo | Errato: tipologia di partita non selezionata. Il sistema non registra la partita e invita l’utente a selezionare un formato di gioco (es. 5vs5, 7vs7, 11vs11). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_6` |
| Test frame | `DT1, SC1, TP1, NP1, PR1, DC2` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e lo slot delle 20:00 del 15/12/2026 presso il Campo Milone Sarno risulta già prenotato nel calendario della struttura. |
| Nota di eseguibilità GUI | Non riproducibile dalla GUI aggiornata: `ORARI LIBERI` mostra solo slot liberi e non permette di selezionare quello già prenotato. L’oracolo resta verificato a livello di dominio da `GestionePartitaControl`. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 15/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente inserisce tutti i parametri e avvia la verifica/creazione della partita. |
| Oracolo | Errato: slot orario non disponibile presso il campo selezionato. Il sistema non crea la partita, avvisa l’utente che la fascia oraria è occupata e suggerisce orari o strutture alternative. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_7` |
| Test frame | `DT1, SC1, TP1, NP1, PR1, DC1, CN2` |
| Pre-condizione | L’utente è autenticato come Giocatore, ha inserito parametri validi su uno slot libero presso il Campo Milone Sarno e visualizza il riepilogo della partita; subito prima della conferma finale si verifica un’interruzione di rete verso il server. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 15/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente preme il pulsante di conferma definitiva nella schermata di riepilogo in assenza di connessione al server. |
| Oracolo | Errato: errore di connessione durante il salvataggio della partita. Il sistema non registra l’evento né blocca lo slot e mostra una notifica di errore invitando l’utente a riprovare. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_8` |
| Test frame | `DT1, SC1, TP1, NP1, PR1, DC1, CN1` |
| Pre-condizione | L’utente è autenticato come Giocatore, si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e lo slot delle 20:00 del 15/12/2026 presso il Campo Milone Sarno (tariffa 60,00 €) è libero. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 15/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Pubblica<br>Azione dell’utente:<br>L’utente inserisce i parametri, visualizza il riepilogo con quota individuale calcolata pari a 6,00 € e preme il pulsante di conferma della creazione. |
| Oracolo | Corretto: il sistema crea la partita con stato “Aperta”, imposta l’utente come Organizzatore, prenota lo slot orario nel calendario del Campo Milone Sarno e mostra un messaggio di conferma all’utente. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.1_9` |
| Test frame | `DT1, SC1, TP1, NP1, PR2, DC1, CN1` |
| Pre-condizione | L'utente è autenticato come Giocatore membro della lega "Amici del Calcetto", si trova nella schermata di creazione partita (FormCreazionePartita), ha connessione attiva e lo slot delle 20:00 del 16/12/2026 presso il Campo Milone Sarno (tariffa 60,00 €) è libero. |
| Flusso di eventi | L'utente ha inserito i seguenti input:<br>• Data e ora: 16/12/2026 20:00<br>• Campo: Campo Milone Sarno<br>• Tipologia: 5vs5<br>• Numero partecipanti: 10<br>• Privacy: Privata (lega Amici del Calcetto)<br>Azione dell’utente:<br>L'utente inserisce i parametri, visualizza il riepilogo con quota individuale calcolata pari a 6,00 € e preme il pulsante di conferma della creazione. |
| Oracolo | Corretto: il sistema crea la partita privata con stato “Aperta”, imposta l’utente come Organizzatore, prenota lo slot orario, non mostra la partita nella bacheca pubblica e mostra un messaggio di conferma. |

#### 1.3.2 Gestione RSVP (RF_PAR_2)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_1` |
| Test frame | `AR3` |
| Pre-condizione | Il Giocatore è autenticato e visualizza i dettagli di una partita in stato "Aperta" con 6/10 partecipanti, alla quale ha già confermato la presenza. |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Conferma presenza<br>• Stato partita: Aperta<br>• Posti liberi: 4<br>Azione dell’utente:<br>L'utente preme di nuovo il pulsante «Ci sono». |
| Oracolo | Errato: partecipazione già confermata dall’utente per questa partita. Il sistema non duplica l'iscrizione, il conteggio resta 6/10 e viene mostrato un avviso. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_2` |
| Test frame | `AR1, SP3` |
| Pre-condizione | Il Giocatore è autenticato, non è iscritto e visualizza i dettagli di una partita in stato "Conclusa". |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Conferma presenza<br>• Stato partita: Conclusa<br>Azione dell’utente:<br>L'utente preme il pulsante «Ci sono». |
| Oracolo | Errato: impossibile aggiornare l’RSVP per una partita non aperta. Il sistema non registra la presenza e mostra un messaggio di errore. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_3` |
| Test frame | `AR1, SP2, DP3` |
| Pre-condizione | Il Giocatore è autenticato, non è iscritto e visualizza i dettagli di una partita in stato "Completa" (10/10 partecipanti). |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Conferma presenza<br>• Stato partita: Completa<br>• Posti liberi: 0<br>Azione dell’utente:<br>L'utente preme il pulsante «Ci sono». |
| Oracolo | Errato: posti esauriti per la partita selezionata. Il sistema non iscrive l'utente, il conteggio resta 10/10 e viene mostrato il messaggio “Partita al completo”. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_4` |
| Test frame | `AR1, SP1, DP2` |
| Pre-condizione | Il Giocatore è autenticato, non è iscritto e visualizza i dettagli di una partita in stato "Aperta" con 9/10 partecipanti. |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Conferma presenza<br>• Stato partita: Aperta<br>• Posti liberi: 1<br>Azione dell’utente:<br>L'utente preme il pulsante «Ci sono». |
| Oracolo | Corretto: il sistema registra l'RSVP, aggiunge l'utente ai partecipanti confermati, aggiorna il conteggio a 10/10, porta la partita nello stato “Completa” e mostra un messaggio di conferma. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_5` |
| Test frame | `AR2, SP1, DP1` |
| Pre-condizione | Il Giocatore è autenticato, ha già confermato la presenza e visualizza i dettagli di una partita in stato "Aperta" con 7/10 partecipanti. |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Ritiro presenza<br>• Stato partita: Aperta<br>• Posti liberi: 3<br>Azione dell’utente:<br>L'utente preme il pulsante «Non ci sono». |
| Oracolo | Corretto: il sistema rimuove la partecipazione dell'utente, libera il posto aggiornando il conteggio a 6/10 e mostra un messaggio di conferma. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.2_6` |
| Test frame | `AR2, SP2, DP3` |
| Pre-condizione | Il Giocatore è autenticato, ha già confermato la presenza e visualizza i dettagli di una partita in stato "Completa" con 10/10 partecipanti. |
| Flusso di eventi | L'utente visualizza la partita con i seguenti valori:<br>• Azione RSVP: Ritiro presenza<br>• Stato partita: Completa<br>• Posti liberi: 0<br>Azione dell’utente:<br>L'utente preme il pulsante «Non ci sono». |
| Oracolo | Corretto: il sistema rimuove la partecipazione dell'utente, aggiorna il conteggio a 9/10, riporta la partita nello stato “Aperta” e mostra un messaggio di conferma (SCD_PAR_StatoPartita). |

#### 1.3.3 Annullamento partita (RF_PAR_3)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.3_1` |
| Test frame | `RA1, RU2` |
| Pre-condizione | L'utente è autenticato come Giocatore non Organizzatore, ha connessione attiva e visualizza una partita in stato "Aperta" programmata per il 15/12/2026 20:00. |
| Flusso di eventi | Dati della richiesta di annullamento:<br>• Ruolo utente: Giocatore non organizzatore<br>• Stato partita: Aperta<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando di annullamento. |
| Oracolo | Errato: utente non autorizzato ad annullare la partita. Il comando di annullamento non è disponibile e la partita resta "Aperta". |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.3_2` |
| Test frame | `RA1, RU1, SA3` |
| Pre-condizione | L'utente è autenticato come Organizzatore, ha connessione attiva e visualizza una partita in stato "Conclusa". |
| Flusso di eventi | Dati della richiesta di annullamento:<br>• Ruolo utente: Organizzatore<br>• Stato partita: Conclusa<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando di annullamento. |
| Oracolo | Errato: impossibile annullare una partita già annullata o conclusa. Il comando di annullamento non è disponibile e la partita resta "Conclusa". |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.3_3` |
| Test frame | `RA1, RU1, SA1, TM2` |
| Pre-condizione | L'utente è autenticato come Organizzatore, ha connessione attiva e visualizza una partita in stato "Aperta" presso il Campo Milone Sarno che inizia tra 1 ora, quindi oltre il tempo limite per l'annullamento. |
| Flusso di eventi | Dati della richiesta di annullamento:<br>• Ruolo utente: Organizzatore<br>• Stato partita: Aperta<br>• Tempo all'inizio: 1 ora<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando di annullamento. |
| Oracolo | Errato: tempo limite per l’annullamento scaduto. Il comando di annullamento non è disponibile; la partita resta nel suo stato e lo slot resta prenotato. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.3_4` |
| Test frame | `RA1, RU1, SA2, TM1, QV2` |
| Pre-condizione | L'utente è autenticato come Organizzatore, ha connessione attiva e visualizza una partita in stato "Completa" programmata per il 15/12/2026 20:00 presso il Campo Milone Sarno, entro il tempo limite, con 10 iscritti di cui 3 hanno già versato la quota di 6,00 €. |
| Flusso di eventi | Dati della richiesta di annullamento:<br>• Ruolo utente: Organizzatore<br>• Stato partita: Completa<br>• Quote versate: 3 su 10<br>• Conferma annullamento: Sì<br>Azione dell’utente:<br>L'utente avvia l'annullamento e conferma. |
| Oracolo | Corretto: il sistema aggiorna lo stato in "Annullata", libera lo slot del Campo Milone Sarno, avvia il rimborso delle quote versate, notifica tutti gli iscritti e mostra un messaggio di conferma all'organizzatore. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_3.3_5` |
| Test frame | `RA1, RU1, SA1, TM1, QV1` |
| Pre-condizione | L'utente è autenticato come Organizzatore, ha connessione attiva e visualizza una partita in stato "Aperta" programmata per il 15/12/2026 20:00 presso il Campo Milone Sarno, entro il tempo limite, con 6 iscritti e nessuna quota versata. |
| Flusso di eventi | Dati della richiesta di annullamento:<br>• Ruolo utente: Organizzatore<br>• Stato partita: Aperta<br>• Quote versate: 0<br>• Conferma annullamento: Sì<br>Azione dell’utente:<br>L'utente avvia l'annullamento e conferma. |
| Oracolo | Corretto: il sistema aggiorna lo stato in "Annullata", libera lo slot del Campo Milone Sarno, notifica tutti gli iscritti senza avviare rimborsi e mostra un messaggio di conferma all'organizzatore. |

### 1.4 Gestione Voto MVP e Notifiche

#### 1.4.1 Voto MVP (RF_POS_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_1` |
| Test frame | `CA1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la connessione di rete è assente; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Stato connessione: Assente durante l’accesso al dettaglio<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita conclusa. |
| Oracolo | Errato: errore di connessione durante l’accesso al dettaglio della partita. Il sistema notifica l’errore e invita a riprovare quando la connessione torna disponibile; nessun voto viene registrato (UC_MVP_1, errore 1.1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_2` |
| Test frame | `CA2, SPM1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) iscritto alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Confermata" e non ancora disputata. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Stato partita: Confermata<br>• Stato connessione: Attiva<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando «Vota l'MVP». |
| Oracolo | Errato: la partita non è conclusa. Il comando di voto non è disponibile e nessun voto viene registrato: il voto è consentito solo a partita conclusa (RF_POS_1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_3` |
| Test frame | `CA2, SPM2, PU1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Giulia Neri) che non ha partecipato alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa". |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Stato partita: Conclusa<br>• Utente votante: Giulia Neri (non partecipante)<br>• Stato connessione: Attiva<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando «Vota l'MVP». |
| Oracolo | Errato: il giocatore non ha partecipato alla partita. Il comando di voto non è disponibile e nessun voto viene registrato. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_4` |
| Test frame | `CA2, SPM2, PU2, FV1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la finestra di votazione è già chiusa e l'utente non ha espresso alcun voto. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Stato votazione: Chiusa<br>• Chiusura votazione: 16/12/2026 21:00<br>• Data/ora corrente: 17/12/2026 10:00<br>• Stato connessione: Attiva<br>Azione dell’utente:<br>L'utente apre il dettaglio della partita e cerca il comando «Vota l'MVP». |
| Oracolo | Errato: votazione chiusa. Il comando di voto non è disponibile e nessun voto viene registrato: il voto è consentito solo dentro la finestra di votazione attiva (UI_MVP_1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_5` |
| Test frame | `CA2, SPM2, PU2, FV2, VP1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente ha già espresso e salvato il proprio voto per Luca Bianchi. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: Marco Rossi<br>• Stato voto precedente: Già espresso (Luca Bianchi)<br>• Stato connessione: Attiva<br>Azioni dell’utente:<br>1. L'utente accede alla sezione di voto MVP della partita.<br>2. L'utente seleziona «Marco Rossi» e tenta di inviare un nuovo voto. |
| Oracolo | Errato: voto già espresso per questa partita. Il sistema rifiuta il secondo voto, notifica che il voto è già stato espresso (un giocatore non può votare più di una volta per lo stesso incontro) e il voto registrato resta invariato (UC_MVP_1, flusso 3.1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_6` |
| Test frame | `CA2, SPM2, PU2, FV2, VP2, GS1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: (nessun giocatore selezionato)<br>• Stato voto precedente: Non espresso<br>• Stato connessione: Attiva<br>Azioni dell’utente:<br>1. L'utente apre il dettaglio della partita conclusa e preme il pulsante «Vota l'MVP».<br>2. L'utente prova a premere «Conferma voto» senza selezionare alcun giocatore. |
| Oracolo | Errato: nessun giocatore selezionato. La conferma non è consentita e nessun voto viene registrato. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_7` |
| Test frame | `CA2, SPM2, PU2, FV2, VP2, GS2` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: Davide Parisi (sé stesso)<br>• Stato voto precedente: Non espresso<br>• Stato connessione: Attiva<br>Azioni dell’utente:<br>1. L'utente apre il dettaglio della partita conclusa e preme il pulsante «Vota l'MVP».<br>2. L'utente cerca il proprio nome nell’elenco dei giocatori da votare. |
| Oracolo | Errato: non è possibile votare sé stessi. Il nome del votante non compare nell’elenco e nessun voto può essere espresso per sé (UI_MVP_1, UI_MVP_2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_8` |
| Test frame | `CA2, SPM2, PU2, FV2, VP2, GS3` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: Paolo Verdi (non partecipante)<br>• Stato voto precedente: Non espresso<br>• Stato connessione: Attiva<br>Azioni dell’utente:<br>1. L'utente apre il dettaglio della partita conclusa e preme il pulsante «Vota l'MVP».<br>2. L'utente cerca «Paolo Verdi» nell’elenco dei giocatori da votare. |
| Oracolo | Errato: il giocatore selezionato non ha partecipato alla partita. Il suo nome non compare nell’elenco e nessun voto può essere registrato: può essere votato solo un partecipante dell’incontro (UC_MVP_1, passo 2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_9` |
| Test frame | `CA2, SPM2, PU2, FV2, VP2, GS4, CC1` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: Luca Bianchi<br>• Stato voto precedente: Non espresso<br>• Stato connessione: Assente al momento della conferma<br>Azioni dell’utente:<br>1. L'utente apre il dettaglio della partita conclusa e preme il pulsante «Vota l'MVP».<br>2. L'utente seleziona «Luca Bianchi».<br>3. La connessione di rete viene interrotta.<br>4. L'utente preme il pulsante «Conferma voto». |
| Oracolo | Errato: errore di connessione durante la conferma del voto. Il sistema non può registrare il voto sul server, notifica l’assenza di connessione e invita a riprovare quando torna disponibile (UC_MVP_1, errore 4.1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_4.1_10` |
| Test frame | `CA2, SPM2, PU2, FV2, VP2, GS4, CC2` |
| Pre-condizione | L'utente è autenticato come Giocatore (Davide Parisi) partecipante alla partita “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00, in stato "Conclusa"; la sessione di voto MVP è aperta (chiude il 16/12/2026 alle 21:00, data corrente 16/12/2026 ore 10:00) e l'utente non ha ancora espresso il proprio voto per l'incontro. |
| Flusso di eventi | Dati della votazione:<br>• Partita: “Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2” del 15/12/2026 21:00<br>• Giocatore votato: Luca Bianchi<br>• Stato voto precedente: Non espresso<br>• Stato connessione: Attiva<br>Azioni dell’utente:<br>1. L'utente apre il dettaglio della partita conclusa e preme il pulsante «Vota l'MVP».<br>2. L'utente seleziona «Luca Bianchi».<br>3. L'utente preme il pulsante «Conferma voto». |
| Oracolo | Corretto: il voto per Luca Bianchi viene salvato per la partita, il conteggio dei voti MVP viene aggiornato e viene mostrata la conferma «Voto registrato» (UC_MVP_1, passi 5–6; UI_MVP_3). |

### 1.5 Gestione Strutture e Pagamenti

#### 1.5.1 Pagamento quota (RF_PAG_1)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_1` |
| Test frame | `SPP1` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di dettaglio della partita. |
| Flusso di eventi | L'utente visualizza nel riepilogo della partita i seguenti dati:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Aperta (8 partecipanti su 10)<br>• Importo Quota: € 6,00<br>Azione dell’utente:<br>Il Giocatore cerca il comando di pagamento della quota. |
| Oracolo | Errato: la partita non si trova nello stato Completa. Il comando di pagamento non è disponibile perché le quote vengono richieste solo quando la partita raggiunge il numero di partecipanti previsto; nessun addebito viene effettuato (UC_PAG_1, entry condition). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_2` |
| Test frame | `SPP2, SQG1` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di dettaglio della partita. |
| Flusso di eventi | L'utente visualizza nel riepilogo della partita i seguenti dati:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10)<br>• Stato Quota Giocatore: Già versata (€ 6,00)<br>Azione dell’utente:<br>Il Giocatore cerca il comando di pagamento della quota. |
| Oracolo | Errato: quota già versata o giocatore non iscritto alla partita. Il Giocatore risulta aver già versato la quota: il comando di pagamento non è disponibile e compare "Quota già versata"; nessun nuovo addebito. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_3` |
| Test frame | `SPP2, SQG2, VTP1` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di dettaglio della partita. |
| Flusso di eventi | L'utente visualizza nel riepilogo della partita i seguenti dati:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10) al momento della scadenza del termine<br>• Stato Quota Giocatore: Da versare (€ 6,00)<br>• Termine di versamento: 28/10/2026, 20:00 (Data/ora corrente: 28/10/2026, 21:30)<br>Azione dell’utente:<br>Il Giocatore cerca il comando di pagamento della quota. |
| Oracolo | Errato: termine per il versamento della quota scaduto. Il comando di pagamento non è disponibile, il sistema segnala che la partita è stata annullata, la porta nello stato "Annullata" e rimborsa le quote già versate (UC_PAG_1, A3; RF_PAG_3). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_4` |
| Test frame | `SPP2, SQG2, VTP2, COP1` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di riepilogo del pagamento della quota. |
| Flusso di eventi | L'utente ha avviato il pagamento con i seguenti dati:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10)<br>• Stato Quota Giocatore: Da versare (€ 6,00)<br>• Termine di versamento: 28/10/2026, 20:00 (Data/ora corrente: 28/10/2026, 15:00)<br>Azione dell’utente:<br>Il Giocatore clicca sul pulsante «Annulla» senza confermare il pagamento. |
| Oracolo | Errato: operazione di pagamento annullata dal giocatore. Il sistema annulla l'operazione, riporta il Giocatore alla pagina della partita e non registra alcun versamento (UC_PAG_1, A1). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_5` |
| Test frame | `SPP2, SQG2, VTP2, COP2, ETP1` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di riepilogo del pagamento della quota. |
| Flusso di eventi | L'utente ha confermato il riepilogo e inserito presso il fornitore esterno i seguenti input:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10)<br>• Stato Quota Giocatore: Da versare (€ 6,00)<br>• Termine di versamento: 28/10/2026, 20:00 (Data/ora corrente: 28/10/2026, 15:00)<br>• Esito fornitore esterno: Pagamento rifiutato (carta non autorizzata)<br>Azione dell’utente:<br>Il Giocatore clicca sul pulsante «Conferma e paga». |
| Oracolo | Errato: pagamento rifiutato dal fornitore esterno. Il sistema segnala il mancato addebito, lascia la quota nello stato non versato e consente un nuovo tentativo entro il termine (UC_PAG_1, E1; UI_PAG_4). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_6` |
| Test frame | `SPP2, SQG2, VTP2, COP2, ETP2` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di riepilogo del pagamento della quota. |
| Flusso di eventi | L'utente ha confermato il riepilogo e avviato la transazione con i seguenti input:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10)<br>• Stato Quota Giocatore: Da versare (€ 6,00)<br>• Termine di versamento: 28/10/2026, 20:00 (Data/ora corrente: 28/10/2026, 15:00)<br>• Esito fornitore esterno: Esito non pervenuto (interruzione di rete)<br>Azione dell’utente:<br>Il Giocatore clicca sul pulsante «Conferma e paga». |
| Oracolo | Errato: esito del pagamento non pervenuto dal fornitore esterno. Il sistema lascia la quota nello stato non versato, non registra alcun addebito e invita il Giocatore a verificare prima di ripetere l'operazione (UC_PAG_1, E2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.1_7` |
| Test frame | `SPP2, SQG2, VTP2, COP2, ETP3` |
| Pre-condizione | Il Giocatore ha effettuato l'accesso e si trova nella schermata di riepilogo del pagamento della quota. |
| Flusso di eventi | L'utente ha confermato il riepilogo e inserito presso il fornitore esterno i seguenti input:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Completa (10 partecipanti su 10)<br>• Stato Quota Giocatore: Da versare (€ 6,00)<br>• Termine di versamento: 28/10/2026, 20:00 (Data/ora corrente: 28/10/2026, 15:00)<br>• Esito fornitore esterno: Pagamento autorizzato e confermato<br>• Quote ancora mancanti: 3<br>Azione dell’utente:<br>Il Giocatore clicca sul pulsante «Conferma e paga». |
| Oracolo | Corretto: il sistema registra la quota come versata, aggiorna le quote mancanti da 3 a 2 e mostra la conferma dell'avvenuto versamento (UC_PAG_1, passo 6; UI_PAG_3). |

#### 1.5.2 Ricezione pagamento campo (RF_PAG_2)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.2_1` |
| Test frame | `SQP1` |
| Pre-condizione | La partita si trova nello stato Completa con quote parzialmente versate. |
| Flusso di eventi | Un partecipante ha completato il versamento della propria quota con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Tariffa Campo: € 60,00<br>• Quote versate: 9 su 10 (1 quota mancante)<br>Azione dell’utente:<br>Il sistema verifica il raggiungimento del totale delle quote della partita. |
| Oracolo | Errato: non tutte le quote della partita risultano versate. La prenotazione dello slot non viene confermata e nessun accredito viene disposto al Gestore (UC_PAG_1, A2). |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.2_2` |
| Test frame | `SQP2, SAG1` |
| Pre-condizione | La partita si trova nello stato Completa e il Gestore del Campo è registrato nel sistema. |
| Flusso di eventi | L'ultimo partecipante ha completato il versamento con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Tariffa Campo: € 60,00<br>• Quote versate: 10 su 10 (tutte le quote versate)<br>• Account pagamento Gestore: Non collegato / Non abilitato<br>Azione dell’utente:<br>Il sistema avvia l'accredito dell'importo al Gestore del Campo. |
| Oracolo | Errato: account di pagamento del Gestore non collegato o non abilitato. Il sistema non dispone l'accredito al Gestore del Campo. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.2_3` |
| Test frame | `SQP2, SAG2, EAC1` |
| Pre-condizione | La partita si trova nello stato Completa e il Gestore del Campo dispone di un account collegato. |
| Flusso di eventi | L'ultimo partecipante ha completato il versamento con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Importo netto Gestore: € 57,00 (su € 60,00 al netto della commissione del 5%)<br>• Quote versate: 10 su 10 (tutte le quote versate)<br>• Account pagamento Gestore: Collegato e valido<br>• Esito fornitore esterno: Errore di comunicazione / Accredito rifiutato<br>Azione dell’utente:<br>Il sistema avvia l'accredito dell'importo al Gestore del Campo. |
| Oracolo | Errato: errore di comunicazione o accredito rifiutato dal fornitore esterno. L'accredito non risulta disposto al Gestore del Campo. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.2_4` |
| Test frame | `SQP2, SAG2, EAC2` |
| Pre-condizione | La partita si trova nello stato Completa e il Gestore del Campo dispone di un account collegato. |
| Flusso di eventi | L'ultimo partecipante ha completato il versamento con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Importo netto Gestore: € 57,00 (su € 60,00 al netto della commissione del 5%)<br>• Quote versate: 10 su 10 (tutte le quote versate)<br>• Account pagamento Gestore: Collegato e valido<br>• Esito fornitore esterno: Accredito confermato<br>Azione dell’utente:<br>Il sistema avvia l'accredito dell'importo al Gestore del Campo. |
| Oracolo | Corretto: il sistema conferma la prenotazione dello slot (partita "Confermata"), dispone l'accredito di € 57,00 al Gestore, al netto della commissione del 5%, e notifica ai Giocatori e al Gestore che la partita è confermata (UC_PAG_1, passi 7–8). |

#### 1.5.3 Rimborso quote (RF_PAG_3)

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.3_1` |
| Test frame | `CAP1` |
| Pre-condizione | L'Organizzatore ha effettuato l'accesso e si trova nella schermata di dettaglio della partita confermata. |
| Flusso di eventi | L'Organizzatore avvia l'annullamento della partita con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Stato Partita: Confermata<br>• Tempistica richiesta: Oltre il tempo limite prestabilito<br>Azione dell’utente:<br>L'Organizzatore cerca il comando di annullamento della partita. |
| Oracolo | Errato: partita non annullata o richiesta oltre il tempo limite. Il tempo limite per l'annullamento è scaduto. Il comando di annullamento non è disponibile; la partita resta nel suo stato e lo slot resta prenotato; nessun rimborso viene avviato. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.3_2` |
| Test frame | `CAP2, PQV1` |
| Pre-condizione | La partita si trova nello stato Completa ed è scaduto il termine per il versamento delle quote. |
| Flusso di eventi | Il sistema rileva l'annullamento della partita con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Causa Annullamento: Scadenza termine pagamento (28/10/2026, 20:00)<br>• Quote versate: 0 su 10 (nessuna quota pagata)<br>Azione dell’utente:<br>Il sistema avvia la procedura di rimborso delle quote. |
| Oracolo | Errato: nessuna quota versata da rimborsare per la partita. La partita passa nello stato "Annullata" e nessun rimborso viene avviato. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.3_3` |
| Test frame | `CAP2, PQV2, ERM1` |
| Pre-condizione | La partita si trova nello stato Completa con quote già versate ed è scaduto il termine di pagamento. |
| Flusso di eventi | Il sistema rileva l'annullamento della partita con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Causa Annullamento: Scadenza termine pagamento (28/10/2026, 20:00)<br>• Quote versate: 9 quote da € 6,00 (totale € 54,00)<br>• Esito fornitore esterno: Errore di comunicazione / Rimborso rifiutato<br>Azione dell’utente:<br>Il sistema invia la richiesta di rimborso al fornitore esterno. |
| Oracolo | Errato: errore di comunicazione o rimborso rifiutato dal fornitore esterno. Le quote versate non risultano rimborsate. |

| Campo | Contenuto |
|---|---|
| Test case ID | `TC_5.3_4` |
| Test frame | `CAP2, PQV2, ERM2` |
| Pre-condizione | La partita si trova nello stato Completa con quote già versate ed è scaduto il termine di pagamento. |
| Flusso di eventi | Il sistema rileva l'annullamento della partita con i seguenti dati di contesto:<br>• Partita: Calcetto 5 vs 5 – Centro Sportivo Arechi, Campo 2<br>• Causa Annullamento: Scadenza termine pagamento (28/10/2026, 20:00)<br>• Quote versate: 9 quote da € 6,00 (totale € 54,00)<br>• Esito fornitore esterno: Rimborso confermato per tutte le quote versate<br>Azione dell’utente:<br>Il sistema invia la richiesta di rimborso al fornitore esterno. |
| Oracolo | Corretto: la partita risulta "Annullata" e le 9 quote versate (totale € 54,00) vengono rimborsate ai Giocatori (RF_PAG_3; SC_PAG_2). |
