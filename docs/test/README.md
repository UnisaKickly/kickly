# Test Plan e Test Case Specification (docs/test)

Qui ci sono le uniche fonti dei test del progetto:

- [`C12_TP.md`](C12_TP.md): Test Plan. Contiene i parametri, le categorie e le
  scelte della category partition e, per ogni requisito, la tabella dei test
  case con i test frame e l'esito (corretto / errato e perche').
- [`C12_TCS.md`](C12_TCS.md): Test Case Specification. Per ogni test case del
  Test Plan dice precondizioni, input concreti e oracolo atteso.

I test case sono decisi in progettazione, NON dedotti dal codice. L'esito atteso
di un test si prende dalla TCS (e dal caso d'uso in `docs/rad/uc`), mai dal
comportamento del codice. Se il codice richiede di cambiare un test case, si
cambia prima il documento, nella stessa PR, e lo si dichiara nel template.

## Id dei test case

Formato unico: **`TC_<g>.<f>_<n>`** (90 test case in totale).

- `g.f` e' la sezione del Test Plan: `g` e' la gestione e `f` la funzionalita'
  (`1.1` registrazione Gestore, `1.2` registrazione Giocatore, `1.3`
  autenticazione, `2.1` lega, `2.2` inviti, `3.1` creazione partita, `3.2` RSVP,
  `3.3` annullamento partita, `4.1` voto MVP, `5.1` pagamento quota, `5.2`
  ricezione pagamento campo, `5.3` rimborso quote).
- `n` e' il numero progressivo nella funzionalita'.
- Esempio: `TC_3.2_5` e' il quinto test case dell'RSVP (RF_PAR_2).
- Gli id non si inventano e non si rinumerano: se serve un test case nuovo si
  aggiunge a Test Plan e TCS (stesso id nei due documenti) nella stessa PR.

## Nome dei test

Il nome del test Dart contiene l'id del test case **in minuscolo e con il punto
sostituito da `_`**, seguito da una descrizione: `TC_3.2_5` ->
`tc_3_2_5_ritiroConPostiLiberi_liberaIlPosto`. Un test per ogni test case.
Il test indica come commento preparazione ed esito atteso.

## Tracciabilita'

`scripts/tracciabilita.sh` legge gli id `TC_<g>.<f>_<n>` da `C12_TCS.md` e cerca
un test con lo stesso id (nella forma del nome sopra) sotto `test/`. La tabella
(test case con e senza test, per funzionalita') compare nel riepilogo della CI
di ogni PR; in locale: `bash scripts/tracciabilita.sh`.
