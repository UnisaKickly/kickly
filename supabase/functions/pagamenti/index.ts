// Edge Function `pagamenti` (KCK-225): onboarding Stripe Connect del Gestore del
// Campo e creazione del pagamento della Quota, in modalita' test.
//
// Perche' sul server: la chiave segreta di Stripe resta solo lato server e
// l'importo lo decide il server, mai il client (DG1 Sicurezza dei dati di
// pagamento, trade-off SDD v1.4 §1.3, mapping §3.3, RNF_IN_1). Nessun dato di
// carta o IBAN passa di qui: il Giocatore paga sulla pagina Checkout di Stripe e
// del Gestore si salva solo l'identificativo dell'account (idAccountPagamenti).
//
// Azioni (campo `azione` del corpo JSON):
// - `onboarding_gestore`: collega l'account Stripe del Gestore (D3).
// - `crea_pagamento`: crea la Checkout Session della Quota (RF_PAG_1, UC_PAG_1)
//   e registra la Transazione `pagamento` in_attesa. Il webhook che la completa
//   e mette la Quota a `versata` e' KCK-231.
// - `disponi_accredito`: invia al Gestore il netto della prenotazione (RF_PAG_2)
//   di una partita Confermata (D26: l'accredito segue la conferma). La chiede
//   il trigger di conferma dopo l'ultimo versamento, con la chiave service
//   role (KCK-379); resta ammessa anche dagli attori della partita.
// - `rimborsa_quote`: rimborsa le quote versate della partita Annullata
//   (RF_PAG_3, KCK-323).
// - `annulla_per_scadenza`: solo con la chiave service role (job pg_cron,
//   KCK-361). Annulla le partite Completa con una quota scaduta e rimborsa le
//   quote versate delle partite Annullata (D6, D25, RNF_PRE_3).

import { createClient } from "jsr:@supabase/supabase-js@2.119.0";
import {
  collegaAccountGestore,
  creaRimborsoStripe,
  creaSessioneCheckout,
  disponiTransferAccredito,
  ErroreStripe,
  type Fetch,
  leggiSessioneCheckout,
  type SessioneCheckout,
} from "./stripe_api.ts";

/**
 * Numero massimo di partite Annullata di cui si ritentano i rimborsi in un giro
 * del job (decisione dei PM su KCK-361): limita la durata della richiesta.
 */
const MAX_PARTITE_PER_GIRO = 20;

/** Formato di un uuid (id delle tabelle), maiuscole o minuscole. */
const FORMATO_UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Configurazione letta dalle variabili d'ambiente. Nessun valore nel codice. */
export interface Configurazione {
  chiaveSegretaStripe: string;
  urlSuccesso: string;
  urlAnnullamento: string;
  urlRitornoAccount: string;
  urlAggiornamentoAccount: string;
  /** Origine ammessa dal CORS, ricavata da STRIPE_SUCCESS_URL. */
  origineConsentita: string;
}

/** Quota letta dal DB insieme a Partecipazione e Partita (entry condition UC_PAG_1). */
export interface DatiQuota {
  id: string;
  /** numeric di PostgreSQL: puo' arrivare come numero o come stringa. */
  importo: unknown;
  statoVersamento: string;
  termineVersamento: string;
  giocatoreId: string;
  rispostaStato: string;
  partitaId: string;
  statoPartita: string;
}

/** Transazione di tipo `pagamento` di una Quota. */
export interface TransazionePagamento {
  id: string;
  stato: string;
  riferimentoEsterno: string;
}

/** Dati della Transazione di pagamento trovata tramite la sessione Checkout. */
export interface TransazioneWebhook {
  id: string;
  stato: string;
  quotaId: string | null;
}

/** Dati autorevoli di prenotazione e Gestore necessari per l'accredito. */
export interface DatiPrenotazioneAccredito {
  id: string;
  partitaId: string;
  nettoGestore: unknown;
  statoPartita: string;
  organizzatoreId: string;
  gestoreCampoId: string;
  idAccountPagamenti: string | null;
}

/** Accredito gia' registrato per una prenotazione. */
export interface TransazioneAccredito {
  id: string;
  stato: string;
  riferimentoEsterno: string;
}

/** Partita letta per il rimborso delle quote (RF_PAG_3). */
export interface DatiPartitaRimborso {
  id: string;
  stato: string;
  organizzatoreId: string;
  /** Prenotazione del campo della partita, se esiste (al piu' una). */
  prenotazioneId: string | null;
}

/**
 * Quota `versata` da rimborsare con il suo pagamento `completata`: l'id del
 * pagamento diventa `transazione_originaria_id` del rimborso (D25) e il suo
 * riferimento esterno e' l'id della Checkout Session.
 */
export interface QuotaVersataRimborso {
  quotaId: string;
  /** numeric di PostgreSQL: puo' arrivare come numero o come stringa. */
  importo: unknown;
  pagamentoId: string;
  riferimentoEsterno: string;
}

/**
 * Tutto cio' che la funzione usa dall'esterno. Viene iniettato perche' i test
 * possano sostituire Stripe (`fetch`), il DB e l'autenticazione con dei finti.
 */
export interface Dipendenze {
  env: (nome: string) => string | undefined;
  fetch: Fetch;
  adesso: () => Date;
  /** Restituisce l'id dell'Account del JWT, o null se il token non e' valido. */
  leggiUtente: (token: string) => Promise<string | null>;
  leggiQuota: (quotaId: string) => Promise<DatiQuota | null>;
  leggiPagamentiQuota: (quotaId: string) => Promise<TransazionePagamento[]>;
  /** Restituisce "conflitto" se il DB rifiuta l'inserimento con 23505. */
  creaTransazione: (dati: {
    quotaId: string;
    importo: number;
    riferimentoEsterno: string;
  }) => Promise<"creata" | "conflitto">;
  /** `dataEsito` e' l'istante della richiesta (Dipendenze.adesso). */
  segnaTransazioneFallita: (
    transazioneId: string,
    dataEsito: Date,
  ) => Promise<void>;
  leggiEventoWebhook: (eventId: string) => Promise<boolean>;
  leggiTransazionePerRiferimento: (
    riferimentoEsterno: string,
  ) => Promise<TransazioneWebhook | null>;
  leggiQuotaWebhook: (
    quotaId: string,
  ) => Promise<{ id: string; statoVersamento: string } | null>;
  aggiornaTransazioneWebhook: (
    transazioneId: string,
    stato: "completata" | "fallita",
    dataEsito: Date,
  ) => Promise<boolean>;
  aggiornaQuotaWebhook: (quotaId: string) => Promise<boolean>;
  registraEventoWebhook: (dati: {
    eventId: string;
    tipo: string;
    riferimentoEsterno: string | null;
  }) => Promise<"registrato" | "conflitto">;
  leggiGestoreCampo: (
    accountId: string,
  ) => Promise<{ idAccountPagamenti: string | null } | null>;
  salvaIdAccountPagamenti: (
    accountId: string,
    idAccountPagamenti: string,
  ) => Promise<void>;
  leggiPrenotazioneAccredito: (
    prenotazioneId: string,
  ) => Promise<DatiPrenotazioneAccredito | null>;
  utentePartecipanteConfermato: (
    partitaId: string,
    accountId: string,
  ) => Promise<boolean>;
  tutteLeQuoteVersate: (partitaId: string) => Promise<boolean>;
  leggiAccreditiPrenotazione: (
    prenotazioneId: string,
  ) => Promise<TransazioneAccredito[]>;
  creaTransazioneAccredito: (dati: {
    prenotazioneId: string;
    gestoreCampoId: string;
    importo: number;
    riferimentoEsterno: string;
    dataEsito: Date;
  }) => Promise<"creata" | "conflitto">;
  leggiPartitaRimborso: (
    partitaId: string,
  ) => Promise<DatiPartitaRimborso | null>;
  /** Solo le quote `versata` della partita, ciascuna col pagamento completato. */
  leggiQuoteVersatePartita: (
    partitaId: string,
  ) => Promise<QuotaVersataRimborso[]>;
  /** Restituisce "conflitto" se il rimborso e' gia' registrato (23505). */
  creaTransazioneRimborso: (dati: {
    quotaId: string;
    transazioneOriginariaId: string;
    importo: number;
    riferimentoEsterno: string;
    dataEsito: Date;
  }) => Promise<"creata" | "conflitto">;
  /** Porta la Quota da `versata` a `rimborsata` (D25). */
  aggiornaQuotaRimborsata: (quotaId: string) => Promise<void>;
  /**
   * Funzione SQL `annulla_partite_per_scadenza` (KCK-361): id delle partite
   * annullate in questo giro. Opzionale solo perche' l'oggetto finto dei test
   * esistenti non la definisce; creaDipendenzeSupabase la implementa sempre.
   */
  annullaPartitePerScadenza?: () => Promise<string[]>;
  /**
   * Funzione SQL `partite_annullate_da_rimborsare` (KCK-361): al piu' `limite`
   * partite Annullata con quote versate e senza accredito disposto. Opzionale
   * per lo stesso motivo di annullaPartitePerScadenza.
   */
  leggiPartiteDaRimborsare?: (limite: number) => Promise<string[]>;
}

/**
 * Esito del rimborso delle quote di una partita Annullata (passi 2-4 di
 * rimborsaQuote), comune a `rimborsa_quote` e `annulla_per_scadenza`.
 */
type EsitoRimborsiPartita =
  | { esito: "nessuna_quota_versata" }
  | { esito: "rimborso_non_ammesso" }
  | { esito: "rimborso_rifiutato" }
  | {
    esito: "rimborso_disposto";
    quoteRimborsate: number;
    totaleCentesimi: number;
  };

/** Evento Stripe ricevuto dal webhook, dopo la verifica della firma. */
interface EventoStripe {
  id: string;
  type: string;
  data: {
    object: Record<string, unknown>;
  };
}

/** Intervallo massimo ammesso tra timestamp firmato e ricezione del webhook. */
const TOLLERANZA_FIRMA_WEBHOOK_MS = 300_000;

/**
 * Legge e valida la configurazione.
 *
 * Restituisce null se manca una variabile, se un URL non e' valido o se la chiave
 * non e' di test (`sk_test_`): cosi' la funzione non chiama mai Stripe con una
 * chiave live o assente. L'origine del CORS si ricava da STRIPE_SUCCESS_URL
 * (decisione dei PM su KCK-225), per non scrivere indirizzi nel codice.
 */
export function leggiConfigurazione(
  env: (nome: string) => string | undefined,
): Configurazione | null {
  const chiaveSegretaStripe = env("STRIPE_SECRET_KEY");
  const urlSuccesso = env("STRIPE_SUCCESS_URL");
  const urlAnnullamento = env("STRIPE_CANCEL_URL");
  const urlRitornoAccount = env("STRIPE_ACCOUNT_RETURN_URL");
  const urlAggiornamentoAccount = env("STRIPE_ACCOUNT_REFRESH_URL");
  if (
    !chiaveSegretaStripe?.startsWith("sk_test_") ||
    !urlSuccesso || !urlAnnullamento || !urlRitornoAccount ||
    !urlAggiornamentoAccount
  ) {
    return null;
  }
  // Tutti e quattro gli URL devono essere validi: uno sbagliato lo scoprirebbe
  // Stripe solo durante il pagamento o l'onboarding.
  let origineConsentita: string;
  try {
    origineConsentita = new URL(urlSuccesso).origin;
    new URL(urlAnnullamento);
    new URL(urlRitornoAccount);
    new URL(urlAggiornamentoAccount);
  } catch {
    return null;
  }
  return {
    chiaveSegretaStripe,
    urlSuccesso,
    urlAnnullamento,
    urlRitornoAccount,
    urlAggiornamentoAccount,
    origineConsentita,
  };
}

/**
 * Punto d'ingresso della funzione: CORS, configurazione, autenticazione e
 * smistamento sull'azione richiesta.
 *
 * Ogni errore inatteso diventa un 500 generico: nei log e nelle risposte non
 * finiscono mai la chiave di Stripe ne' i dettagli delle risposte di Stripe.
 */
export async function gestisciRichiesta(
  req: Request,
  dipendenze: Dipendenze,
): Promise<Response> {
  // Stripe invia il webhook senza JWT utente: lo si instrada dalla firma prima
  // della configurazione e dell'autenticazione usate dalle azioni dell'app.
  if (req.method === "POST" && req.headers.has("stripe-signature")) {
    try {
      return await gestisciWebhookStripe(req, dipendenze);
    } catch (errore) {
      console.error(
        "pagamenti: errore interno webhook",
        errore instanceof Error ? errore.name : "",
      );
      return rispondiErrore(500, "errore_interno", "errore interno", null);
    }
  }

  const configurazione = leggiConfigurazione(dipendenze.env);
  if (configurazione === null) {
    console.error("pagamenti: configurazione non valida");
    return rispondiErrore(
      500,
      "configurazione_non_valida",
      "configurazione non valida",
      null,
    );
  }
  const origine = configurazione.origineConsentita;

  // Preflight CORS della versione web dell'app (GitHub Pages).
  if (req.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: intestazioniCors(origine),
    });
  }
  if (req.method !== "POST") {
    return rispondiErrore(
      405,
      "metodo_non_ammesso",
      "metodo non ammesso",
      origine,
    );
  }

  // Tutto cio' che segue e' dentro il try, autenticazione compresa: anche un
  // errore di leggiUtente diventa una risposta con gli header CORS.
  try {
    const token = req.headers.get("Authorization")?.replace(
      /^Bearer\s+/i,
      "",
    );
    // Il job pg_cron (KCK-361) si autentica con la chiave service role, non con
    // il JWT di un utente: si confronta con quella dell'ambiente prima di
    // leggiUtente, senza fidarsi dei claim di un token non verificato.
    if (token && await eChiaveServizio(token, dipendenze.env)) {
      return await gestisciRichiestaServizio(req, configurazione, dipendenze);
    }
    const accountId = token ? await dipendenze.leggiUtente(token) : null;
    if (accountId === null) {
      return rispondiErrore(
        401,
        "non_autenticato",
        "utente non autenticato",
        origine,
      );
    }

    let corpo: Record<string, unknown>;
    try {
      const json = await req.json();
      if (typeof json !== "object" || json === null || Array.isArray(json)) {
        throw new Error();
      }
      corpo = json as Record<string, unknown>;
    } catch {
      return rispondiErrore(
        400,
        "richiesta_non_valida",
        "corpo della richiesta non valido",
        origine,
      );
    }

    switch (corpo.azione) {
      case "onboarding_gestore":
        return await onboardingGestore(accountId, configurazione, dipendenze);
      case "crea_pagamento":
        // quota_id deve essere un uuid: altrimenti si risponde senza leggere il DB.
        if (
          typeof corpo.quota_id !== "string" ||
          !FORMATO_UUID.test(corpo.quota_id)
        ) {
          return rispondiErrore(
            400,
            "richiesta_non_valida",
            "quota_id mancante",
            origine,
          );
        }
        return await creaPagamento(
          accountId,
          corpo.quota_id,
          configurazione,
          dipendenze,
        );
      case "disponi_accredito":
        if (
          typeof corpo.prenotazione_id !== "string" ||
          !FORMATO_UUID.test(corpo.prenotazione_id)
        ) {
          return rispondiErrore(
            400,
            "richiesta_non_valida",
            "prenotazione_id mancante",
            origine,
          );
        }
        return await disponiAccredito(
          accountId,
          corpo.prenotazione_id,
          configurazione,
          dipendenze,
        );
      case "rimborsa_quote":
        if (
          typeof corpo.partita_id !== "string" ||
          !FORMATO_UUID.test(corpo.partita_id)
        ) {
          return rispondiErrore(
            400,
            "richiesta_non_valida",
            "partita_id mancante",
            origine,
          );
        }
        return await rimborsaQuote(
          accountId,
          corpo.partita_id,
          configurazione,
          dipendenze,
        );
      case "annulla_per_scadenza":
        // Riservata al job del server: un utente autenticato non la puo' avviare.
        return rispondiErrore(
          403,
          "attore_non_autorizzato",
          "azione riservata al server",
          origine,
        );
      default:
        return rispondiErrore(
          400,
          "azione_non_valida",
          "azione sconosciuta",
          origine,
        );
    }
  } catch (errore) {
    if (errore instanceof ErroreStripe) {
      // Errore Stripe o rete interrotta (E2): nessuna transazione completata e la
      // Quota resta da_versare (DG2). Si logga solo lo stato HTTP.
      console.error(
        `pagamenti: errore Stripe (stato ${errore.stato ?? "rete"})`,
      );
      return rispondiErrore(
        502,
        "servizio_pagamento_non_disponibile",
        "servizio di pagamento non disponibile, riprova",
        origine,
      );
    }
    console.error(
      "pagamenti: errore interno",
      errore instanceof Error ? errore.name : "",
    );
    return rispondiErrore(500, "errore_interno", "errore interno", origine);
  }
}

/**
 * Vero se `token` coincide con SUPABASE_SERVICE_ROLE_KEY dell'ambiente.
 *
 * Si confrontano le impronte SHA-256 byte per byte senza uscire prima, cosi' il
 * tempo di risposta non dice quanti caratteri iniziali sono giusti. Se la
 * variabile manca il confronto non riesce mai.
 */
async function eChiaveServizio(
  token: string,
  env: (nome: string) => string | undefined,
): Promise<boolean> {
  const chiaveServizio = env("SUPABASE_SERVICE_ROLE_KEY");
  if (!chiaveServizio) {
    return false;
  }
  const codifica = new TextEncoder();
  const [impronta, improntaAttesa] = await Promise.all([
    crypto.subtle.digest("SHA-256", codifica.encode(token)),
    crypto.subtle.digest("SHA-256", codifica.encode(chiaveServizio)),
  ]);
  const a = new Uint8Array(impronta);
  const b = new Uint8Array(improntaAttesa);
  let differenza = 0;
  for (let i = 0; i < a.length; i++) {
    differenza |= a[i] ^ b[i];
  }
  return differenza === 0;
}

/**
 * Richiesta autenticata con la chiave service role. Sono ammesse solo
 * `annulla_per_scadenza` del job pg_cron (KCK-361) e `disponi_accredito`
 * chiesta dal trigger di conferma dopo l'ultimo versamento (KCK-379, D26):
 * in questo caso non c'e' un utente, quindi non si controlla l'attore.
 */
async function gestisciRichiestaServizio(
  req: Request,
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  let corpo: unknown;
  try {
    corpo = await req.json();
  } catch {
    return rispondiErrore(
      400,
      "richiesta_non_valida",
      "corpo della richiesta non valido",
      origine,
    );
  }
  // Un JSON valido che non e' un oggetto (array, numero, null) e' una
  // richiesta non valida, come nel ramo utente.
  if (typeof corpo !== "object" || corpo === null || Array.isArray(corpo)) {
    return rispondiErrore(
      400,
      "richiesta_non_valida",
      "corpo della richiesta non valido",
      origine,
    );
  }
  const richiesta = corpo as Record<string, unknown>;
  switch (richiesta.azione) {
    case "annulla_per_scadenza":
      return await annullaPerScadenza(configurazione, dipendenze);
    case "disponi_accredito":
      // Stessa validazione del ramo utente: senza uuid il DB non si legge.
      if (
        typeof richiesta.prenotazione_id !== "string" ||
        !FORMATO_UUID.test(richiesta.prenotazione_id)
      ) {
        return rispondiErrore(
          400,
          "richiesta_non_valida",
          "prenotazione_id mancante",
          origine,
        );
      }
      return await disponiAccredito(
        null,
        richiesta.prenotazione_id,
        configurazione,
        dipendenze,
      );
    default:
      return rispondiErrore(
        403,
        "attore_non_autorizzato",
        "con la chiave di servizio sono ammesse solo annulla_per_scadenza e disponi_accredito",
        origine,
      );
  }
}

/**
 * Verifica e valida il webhook Stripe prima di qualunque accesso ai dati.
 *
 * Gli eventi non pertinenti vengono confermati senza scritture. Per gli eventi
 * rilevanti controlla prima il registro persistente, applica solo le transizioni
 * necessarie e registra l'evento dopo tutte le scritture riuscite.
 */
async function gestisciWebhookStripe(
  req: Request,
  dipendenze: Dipendenze,
): Promise<Response> {
  const segreto = dipendenze.env("STRIPE_WEBHOOK_SECRET");
  if (!segreto) {
    console.error("pagamenti: segreto webhook non configurato");
    return rispondiErrore(
      500,
      "configurazione_non_valida",
      "configurazione webhook non valida",
      null,
    );
  }

  let corpoGrezzo: string;
  try {
    corpoGrezzo = await req.text();
  } catch {
    return erroreWebhookNonValido();
  }

  const intestazioneFirma = req.headers.get("stripe-signature");
  if (
    intestazioneFirma === null ||
    !await verificaFirmaWebhook(
      intestazioneFirma,
      corpoGrezzo,
      segreto,
      dipendenze.adesso(),
    )
  ) {
    return erroreWebhookNonValido();
  }

  let json: unknown;
  try {
    json = JSON.parse(corpoGrezzo);
  } catch {
    return erroreWebhookNonValido();
  }
  if (!eEventoStripe(json)) return erroreWebhookNonValido();

  const oggetto = json.data.object;
  if (
    tipoEventoPagamento(json.type) &&
    (oggetto.object !== "checkout.session" ||
      typeof oggetto.id !== "string" ||
      oggetto.id.length === 0)
  ) {
    return erroreWebhookNonValido();
  }

  // Una Checkout completata ma non pagata puo' ricevere in seguito l'evento
  // asincrono di successo: non registrarla come versata in questa fase.
  if (
    json.type === "checkout.session.completed" &&
    oggetto.payment_status !== "paid"
  ) {
    return rispostaWebhookRicevuto();
  }

  if (!tipoEventoPagamento(json.type)) {
    return rispostaWebhookRicevuto();
  }

  // Il registro persistente rende innocua la riconsegna dello stesso event.id.
  if (await dipendenze.leggiEventoWebhook(json.id)) {
    return rispostaWebhookRicevuto();
  }

  const riferimentoEsterno = oggetto.id as string;
  const dataEsito = dipendenze.adesso();
  const eventoRiuscito = json.type === "checkout.session.completed" ||
    json.type === "checkout.session.async_payment_succeeded";

  if (eventoRiuscito) {
    const quotaId = leggiQuotaIdEvento(oggetto);
    if (quotaId === null) {
      return await registraEventoWebhookEConferma(
        json,
        riferimentoEsterno,
        dipendenze,
      );
    }

    const [transazione, quota] = await Promise.all([
      dipendenze.leggiTransazionePerRiferimento(riferimentoEsterno),
      dipendenze.leggiQuotaWebhook(quotaId),
    ]);
    if (transazione === null || quota === null) {
      return await registraEventoWebhookEConferma(
        json,
        riferimentoEsterno,
        dipendenze,
      );
    }
    if (transazione.quotaId !== quota.id) {
      throw new Error("transazione e quota del webhook non coerenti");
    }

    // Una coppia gia' allineata non richiede altre scritture, ma l'evento viene
    // comunque registrato per impedire elaborazioni ripetute.
    if (
      transazione.stato === "completata" &&
      quota.statoVersamento === "versata"
    ) {
      return await registraEventoWebhookEConferma(
        json,
        riferimentoEsterno,
        dipendenze,
      );
    }

    await dipendenze.aggiornaTransazioneWebhook(
      transazione.id,
      "completata",
      dataEsito,
    );
    if (quota.statoVersamento !== "versata") {
      // L'aggiornamento della Quota attiva il trigger DB D26: qui non si scrivono
      // direttamente Partita o Prenotazione.
      await dipendenze.aggiornaQuotaWebhook(quota.id);
    }
  } else {
    const transazione = await dipendenze.leggiTransazionePerRiferimento(
      riferimentoEsterno,
    );
    if (transazione === null) {
      return await registraEventoWebhookEConferma(
        json,
        riferimentoEsterno,
        dipendenze,
      );
    }

    // Un esito fallito non deve mai retrocedere una Transazione gia' finalizzata.
    if (transazione.stato === "in_attesa") {
      await dipendenze.aggiornaTransazioneWebhook(
        transazione.id,
        "fallita",
        dataEsito,
      );
    }
  }

  return await registraEventoWebhookEConferma(
    json,
    riferimentoEsterno,
    dipendenze,
  );
}

/**
 * Registra un Checkout Session associato alla Quota indicata nei metadata.
 *
 * Un metadata mancante o non valido identifica una sessione orfana, che va
 * comunque riconosciuta per evitare retry infiniti di Stripe.
 */
function leggiQuotaIdEvento(
  oggetto: Record<string, unknown>,
): string | null {
  const metadata = oggetto.metadata;
  if (
    typeof metadata !== "object" || metadata === null ||
    Array.isArray(metadata)
  ) {
    return null;
  }
  const quotaId = (metadata as Record<string, unknown>).quota_id;
  return typeof quotaId === "string" && FORMATO_UUID.test(quotaId)
    ? quotaId
    : null;
}

/**
 * Memorizza l'evento dopo le mutazioni riuscite; una chiave primaria in conflitto
 * indica una consegna concorrente gia' accettata e si risponde comunque 200.
 */
async function registraEventoWebhookEConferma(
  evento: EventoStripe,
  riferimentoEsterno: string,
  dipendenze: Dipendenze,
): Promise<Response> {
  await dipendenze.registraEventoWebhook({
    eventId: evento.id,
    tipo: evento.type,
    riferimentoEsterno,
  });
  return rispostaWebhookRicevuto();
}

/** Risposta 200 con cui Stripe considera ricevuto l'evento. */
function rispostaWebhookRicevuto(): Response {
  return rispondi(200, { ricevuto: true }, null);
}

/**
 * Controlla la firma HMAC-SHA256 sul body originale e limita il riuso della
 * firma a cinque minuti, come protezione da replay di richieste vecchie.
 */
async function verificaFirmaWebhook(
  intestazione: string,
  corpoGrezzo: string,
  segreto: string,
  adesso: Date,
): Promise<boolean> {
  const firma = leggiIntestazioneFirma(intestazione);
  if (firma === null) return false;

  const timestampMs = firma.timestamp * 1000;
  if (
    !Number.isSafeInteger(timestampMs) ||
    Math.abs(adesso.getTime() - timestampMs) > TOLLERANZA_FIRMA_WEBHOOK_MS
  ) {
    return false;
  }

  const chiave = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(segreto),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const messaggio = new TextEncoder().encode(
    `${firma.timestamp}.${corpoGrezzo}`,
  );
  for (const firmaEsadecimale of firma.firme) {
    const bytesFirma = decodificaFirmaEsadecimale(firmaEsadecimale);
    if (
      await crypto.subtle.verify("HMAC", chiave, bytesFirma, messaggio)
    ) {
      return true;
    }
  }
  return false;
}

/**
 * Estrae il timestamp e le firme v1 da Stripe-Signature, rifiutando header
 * incompleti o con timestamp duplicato.
 */
function leggiIntestazioneFirma(
  intestazione: string,
): { timestamp: number; firme: string[] } | null {
  let timestamp: number | null = null;
  const firme: string[] = [];
  for (const elemento of intestazione.split(",")) {
    const separatore = elemento.indexOf("=");
    if (separatore < 1) continue;
    const nome = elemento.slice(0, separatore).trim();
    const valore = elemento.slice(separatore + 1).trim();
    if (nome === "t") {
      if (timestamp !== null || !/^\d+$/.test(valore)) return null;
      timestamp = Number(valore);
    } else if (nome === "v1" && /^[0-9a-f]{64}$/i.test(valore)) {
      firme.push(valore);
    }
  }
  if (
    timestamp === null || !Number.isSafeInteger(timestamp) || firme.length === 0
  ) {
    return null;
  }
  return { timestamp, firme };
}

/** Converte una firma esadecimale gia' validata in un ArrayBuffer per Web Crypto. */
function decodificaFirmaEsadecimale(firma: string): ArrayBuffer {
  const byte = new Uint8Array(firma.length / 2);
  for (let i = 0; i < byte.length; i++) {
    byte[i] = Number.parseInt(firma.slice(i * 2, i * 2 + 2), 16);
  }
  return byte.buffer;
}

/** Verifica la struttura minima dell'envelope Stripe prima di leggerne i campi. */
function eEventoStripe(valore: unknown): valore is EventoStripe {
  if (typeof valore !== "object" || valore === null || Array.isArray(valore)) {
    return false;
  }
  const evento = valore as Record<string, unknown>;
  if (
    typeof evento.id !== "string" || evento.id.length === 0 ||
    typeof evento.type !== "string" || evento.type.length === 0 ||
    typeof evento.data !== "object" || evento.data === null ||
    Array.isArray(evento.data)
  ) {
    return false;
  }
  const dati = evento.data as Record<string, unknown>;
  return typeof dati.object === "object" &&
    dati.object !== null &&
    !Array.isArray(dati.object);
}

/** Indica gli eventi Checkout che il successivo step dovra' applicare. */
function tipoEventoPagamento(tipo: string): boolean {
  return tipo === "checkout.session.completed" ||
    tipo === "checkout.session.async_payment_succeeded" ||
    tipo === "checkout.session.expired" ||
    tipo === "checkout.session.async_payment_failed";
}

/** Risposta 400 uniforme per firma mancante/errata o payload non valido. */
function erroreWebhookNonValido(): Response {
  return rispondiErrore(
    400,
    "richiesta_non_valida",
    "webhook non valido",
    null,
  );
}

/**
 * Durata della finestra delle chiavi di idempotenza (pagamento e onboarding):
 * 10 minuti. Serve perche' Stripe conserva per 24 ore anche le risposte 500
 * associate a una chiave: con la finestra, dopo un errore si puo' riprovare
 * dalla finestra successiva (decisione dei PM su KCK-225).
 */
const FINESTRA_IDEMPOTENZA_MS = 600_000;

/**
 * Azione `onboarding_gestore` (D3, RF_PAG_2).
 *
 * Ordine delle chiamate (non c'e' sequence diagram):
 * 1. leggiGestoreCampo(): solo un Gestore del Campo puo' collegare un account;
 * 2. collegaAccountGestore(): se manca l'account lo crea su Stripe con la chiave
 *    `onboarding_<account_id>_<finestra>` e lo fa salvare con
 *    salvaIdAccountPagamenti() prima di chiedere il link;
 * 3. risposta con l'URL dell'onboarding ospitato da Stripe.
 */
async function onboardingGestore(
  accountId: string,
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  const gestore = await dipendenze.leggiGestoreCampo(accountId);
  if (gestore === null) {
    return rispondiErrore(
      403,
      "non_gestore",
      "solo il Gestore del Campo puo' collegare un account",
      origine,
    );
  }

  const collegamento = await collegaAccountGestore(
    dipendenze.fetch,
    configurazione.chiaveSegretaStripe,
    {
      idAccountPagamenti: gestore.idAccountPagamenti,
      urlRitorno: configurazione.urlRitornoAccount,
      urlAggiornamento: configurazione.urlAggiornamentoAccount,
      // Stessa finestra di 10 minuti del pagamento, stesso orologio iniettato.
      // Un account creato su Stripe ma non salvato (errore tra le due finestre)
      // resta orfano solo in modalita' test e non ha effetti; una volta salvato,
      // idAccountPagamenti impedisce altri duplicati.
      chiaveIdempotenza: `onboarding_${accountId}_${
        Math.floor(dipendenze.adesso().getTime() / FINESTRA_IDEMPOTENZA_MS)
      }`,
      salvaIdAccount: (id) => dipendenze.salvaIdAccountPagamenti(accountId, id),
    },
  );
  return rispondi(200, { url: collegamento.url }, origine);
}

/**
 * Azione `crea_pagamento` (RF_PAG_1, UC_PAG_1, D25, D27).
 *
 * Ordine delle chiamate:
 * 1. leggiQuota(): verifica le entry condition di UC_PAG_1 nell'ordine Quota del
 *    chiamante, Quota da_versare, iscritto, partita Completa, termine non
 *    scaduto; da qui in poi si usa quota.id letto dal DB;
 * 2. leggiPagamentiQuota(): se c'e' un pagamento completata si risponde
 *    "pagamento in verifica" senza chiamare Stripe; se ce n'e' uno in_attesa si guarda la
 *    sessione su Stripe (open: stesso URL; complete: si attende il webhook di
 *    KCK-231; expired o non trovata da Stripe (404 resource_missing): la
 *    transazione diventa fallita e se ne crea una nuova);
 * 3. creaSessioneCheckout() con l'importo letto dal DB e la chiave di idempotenza
 *    `pagamento_<quota_id>_<n>_<finestra>`, n = pagamenti falliti della Quota,
 *    finestra = adesso / 10 minuti;
 * 4. creaTransazione() `pagamento` in_attesa con riferimento = id della sessione.
 */
async function creaPagamento(
  accountId: string,
  quotaIdRichiesta: string,
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  const chiave = configurazione.chiaveSegretaStripe;

  // 1. Entry condition di UC_PAG_1, in quest'ordine: Quota del chiamante, stato
  //    del versamento, iscrizione, stato della partita, termine. Lo stato del
  //    versamento viene prima della partita perche' D8 vuole "Quota gia' versata"
  //    per una Quota versata qualunque sia lo stato della partita (TF_PAG_07).
  //    Una Quota di un altro Giocatore risponde come una Quota inesistente, per
  //    non rivelarne l'esistenza.
  const quota = await dipendenze.leggiQuota(quotaIdRichiesta);
  if (quota === null || quota.giocatoreId !== accountId) {
    return rispondiErrore(
      404,
      "quota_non_trovata",
      "quota non trovata",
      origine,
    );
  }
  // Da qui si usa l'id letto dal DB, non quello del corpo: lo stesso uuid scritto
  // in maiuscolo darebbe un'altra chiave di idempotenza e un'altra sessione.
  const quotaId = quota.id;
  // versata e rimborsata hanno codici distinti: una Quota rimborsata non e'
  // "gia' versata". Ogni altro valore e' escluso dal CHECK del DB (D25), quindi
  // e' un guasto del server e diventa errore_interno.
  if (quota.statoVersamento === "versata") {
    return rispondiErrore(
      409,
      "quota_gia_versata",
      "la quota non e' da versare",
      origine,
    );
  }
  if (quota.statoVersamento === "rimborsata") {
    return rispondiErrore(
      409,
      "quota_rimborsata",
      "la quota non e' da versare",
      origine,
    );
  }
  if (quota.statoVersamento !== "da_versare") {
    throw new Error("stato_versamento non ammesso");
  }
  if (quota.rispostaStato !== "confermata") {
    return rispondiErrore(
      409,
      "non_iscritto",
      "non risulti iscritto alla partita",
      origine,
    );
  }
  if (quota.statoPartita !== "Completa") {
    return rispondiErrore(
      409,
      "partita_non_completa",
      "la partita non e' nello stato Completa",
      origine,
    );
  }
  const termine = new Date(quota.termineVersamento).getTime();
  if (Number.isNaN(termine)) {
    throw new Error("termine_versamento non valido");
  }
  // Un solo istante per tutta la richiesta: termine e finestra della chiave di
  // idempotenza si calcolano sullo stesso orologio (iniettato nei test).
  const adesso = dipendenze.adesso().getTime();
  if (termine <= adesso) {
    return rispondiErrore(
      409,
      "termine_scaduto",
      "il termine per il versamento e' scaduto",
      origine,
    );
  }

  // L'importo viene solo dal DB (D25: importo = quotaIndividuale); qualunque
  // importo mandato dal client e' ignorato. Se non e' un numero finito ci si
  // ferma prima di chiamare Stripe.
  const importo = Number(quota.importo);
  if (!Number.isFinite(importo)) {
    throw new Error("importo della quota non valido");
  }
  // Math.round esplicito: 8.29 * 100 in virgola mobile vale 828.999...
  const importoCentesimi = Math.round(importo * 100);

  // 2. Pagamento gia' avviato per questa Quota.
  const pagamenti = await dipendenze.leggiPagamentiQuota(quotaId);
  // Pagamento gia' completato su Stripe ma Quota non ancora versata: si attende
  // il webhook di KCK-231 senza chiamare Stripe, per non creare una seconda
  // sessione per la stessa Quota (DG2).
  if (pagamenti.some((t) => t.stato === "completata")) {
    return rispostaPagamentoInVerifica(origine);
  }
  let falliti = pagamenti.filter((t) => t.stato === "fallita").length;
  const inAttesa = pagamenti.find((t) => t.stato === "in_attesa");
  if (inAttesa !== undefined) {
    const sessione = await leggiSessioneSeEsiste(
      dipendenze,
      chiave,
      inAttesa.riferimentoEsterno,
    );
    if (sessione !== null && sessione.status !== "expired") {
      return rispostaSessioneEsistente(sessione, origine);
    }
    // Sessione scaduta o che Stripe non trova: non ha addebitato nulla, il
    // Giocatore puo' riprovare.
    await dipendenze.segnaTransazioneFallita(inAttesa.id, new Date(adesso));
    falliti += 1;
  }

  // 3. Nuova sessione. Chiave `pagamento_<quota_id>_<n>_<finestra>` (decisione
  //    dei PM su KCK-225): una richiesta ripetuta nella stessa finestra di 10
  //    minuti riceve da Stripe la stessa sessione (DG2); n cresce dopo un
  //    pagamento fallito. La finestra serve perche' Stripe conserva per 24 ore
  //    anche le risposte 500 associate a una chiave: senza finestra, dopo un 500
  //    il Giocatore non potrebbe riprovare per un giorno. Il doppio URL tra due
  //    finestre lo impedisce l'indice univoco su transazione (un solo pagamento
  //    non fallito per Quota, D27) gestito al passo 4.
  const finestra = Math.floor(adesso / FINESTRA_IDEMPOTENZA_MS);
  const sessione = await creaSessioneCheckout(dipendenze.fetch, chiave, {
    importoCentesimi,
    quotaId,
    partitaId: quota.partitaId,
    urlSuccesso: configurazione.urlSuccesso,
    urlAnnullamento: configurazione.urlAnnullamento,
    chiaveIdempotenza: `pagamento_${quotaId}_${falliti}_${finestra}`,
  });

  // 4. Registrazione della Transazione in_attesa.
  const esito = await dipendenze.creaTransazione({
    quotaId,
    importo,
    riferimentoEsterno: sessione.id,
  });
  if (esito === "conflitto") {
    // Richiesta concorrente: l'indice univoco del DB ha gia' un pagamento non
    // fallito per la Quota. Se e' completata si attende il webhook; se e'
    // in_attesa si restituisce la sua sessione; negli altri casi la situazione
    // e' transitoria e un nuovo tentativo funziona (pagamento_in_corso).
    const riletti = await dipendenze.leggiPagamentiQuota(quotaId);
    if (riletti.some((t) => t.stato === "completata")) {
      return rispostaPagamentoInVerifica(origine);
    }
    const registrata = riletti.find((t) => t.stato === "in_attesa");
    if (registrata === undefined) {
      return rispostaPagamentoInCorso(origine);
    }
    // Sessione scaduta o che Stripe non trova (404 resource_missing): l'altra
    // richiesta non ha un URL valido da restituire, si puo' riprovare.
    const esistente = registrata.riferimentoEsterno === sessione.id
      ? sessione
      : await leggiSessioneSeEsiste(
        dipendenze,
        chiave,
        registrata.riferimentoEsterno,
      );
    if (esistente === null || esistente.status === "expired") {
      return rispostaPagamentoInCorso(origine);
    }
    return rispostaSessioneEsistente(esistente, origine);
  }

  return rispondi(200, { url: sessione.url }, origine);
}

/**
 * Dispone e registra il transfer al Gestore del Campo per RF_PAG_2.
 *
 * `accountId` e' l'utente che chiede l'accredito, oppure `null` quando lo
 * chiede il server con la chiave service role (trigger di conferma, KCK-379):
 * solo in quel caso si salta il controllo dell'attore.
 *
 * Verifica sul server che la prenotazione esista, la partita sia Confermata
 * (D26: l'accredito segue la conferma della partita), tutte
 * le quote siano versate e il Gestore abbia un account Stripe collegato. Il
 * netto viene letto da `prenotazione.netto_gestore`, mai dal client. Una
 * transazione gia' presente o un conflitto di inserimento impediscono un nuovo
 * accredito; la chiave Stripe stabile per prenotazione copre richieste ripetute
 * e concorrenti.
 */
async function disponiAccredito(
  accountId: string | null,
  prenotazioneIdRichiesta: string,
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  const prenotazione = await dipendenze.leggiPrenotazioneAccredito(
    prenotazioneIdRichiesta,
  );
  if (prenotazione === null) {
    return rispondiErrore(
      404,
      "prenotazione_non_trovata",
      "prenotazione non trovata",
      origine,
    );
  }

  // Limita l'accredito agli attori legati alla partita: partecipante confermato,
  // organizzatore o Gestore proprietario del campo; evita accessi indebiti e
  // blocca la richiesta prima di controlli economici o chiamate a Stripe.
  // La richiesta del server (accountId null) e' gia' autenticata dalla chiave
  // service role e non ha un attore da controllare.
  const attoreAutorizzato = accountId === null ||
    accountId === prenotazione.organizzatoreId ||
    accountId === prenotazione.gestoreCampoId ||
    await dipendenze.utentePartecipanteConfermato(
      prenotazione.partitaId,
      accountId,
    );
  if (!attoreAutorizzato) {
    return rispondiErrore(
      403,
      "attore_non_autorizzato",
      "utente non autorizzato ad avviare l'accredito per la partita",
      origine,
    );
  }

  const accrediti = await dipendenze.leggiAccreditiPrenotazione(
    prenotazione.id,
  );
  if (accrediti.some((transazione) => transazione.stato !== "fallita")) {
    return rispondiErrore(
      409,
      "accredito_gia_disposto",
      "accredito gia' disposto per la prenotazione",
      origine,
    );
  }
  // D26: l'accredito segue la conferma della partita (KCK-379).
  if (prenotazione.statoPartita !== "Confermata") {
    return rispondiErrore(
      409,
      "partita_non_confermata",
      "la partita non e' nello stato Confermata",
      origine,
    );
  }
  if (!await dipendenze.tutteLeQuoteVersate(prenotazione.partitaId)) {
    return rispondiErrore(
      409,
      "quote_non_versate",
      "non tutte le quote della partita sono state versate",
      origine,
    );
  }
  if (!prenotazione.idAccountPagamenti) {
    return rispondiErrore(
      409,
      "gestore_non_collegato",
      "account di pagamento del Gestore non collegato",
      origine,
    );
  }

  const netto = Number(prenotazione.nettoGestore);
  if (!Number.isFinite(netto) || netto <= 0) {
    throw new Error("netto_gestore non valido");
  }
  const importoCentesimi = Math.round(netto * 100);
  const transfer = await disponiTransferAccredito(
    dipendenze.fetch,
    configurazione.chiaveSegretaStripe,
    {
      importoCentesimi,
      idAccountPagamenti: prenotazione.idAccountPagamenti,
      partitaId: prenotazione.partitaId,
      chiaveIdempotenza: `accredito_${prenotazione.id}`,
    },
  );
  const esito = await dipendenze.creaTransazioneAccredito({
    prenotazioneId: prenotazione.id,
    gestoreCampoId: prenotazione.gestoreCampoId,
    importo: netto,
    riferimentoEsterno: transfer.id,
    dataEsito: dipendenze.adesso(),
  });
  if (esito === "conflitto") {
    return rispondiErrore(
      409,
      "accredito_gia_disposto",
      "accredito gia' disposto per la prenotazione",
      origine,
    );
  }
  return rispondi(200, { esito: "accredito_disposto" }, origine);
}

/**
 * Azione `rimborsa_quote` (RF_PAG_3, UC_PAG_1 A3, D6, D25, KCK-323).
 *
 * Ordine delle chiamate (non c'e' sequence diagram):
 * 1. leggiPartitaRimborso(): la partita deve esistere, il chiamante deve
 *    esserne l'organizzatore e la partita deve essere Annullata;
 * 2. leggiQuoteVersatePartita(): solo le quote `versata`; se non ce ne sono
 *    non parte nessun rimborso (`nessuna_quota_versata`, TC_5.3_2);
 * 3. leggiAccreditiPrenotazione(): se il netto e' gia' stato accreditato al
 *    Gestore il rimborso non e' ammesso (caso non coperto dal RAD, lo decidono
 *    i PM);
 * 4. per ogni quota: payment_intent dalla Checkout Session del pagamento,
 *    rimborso su Stripe con chiave `rimborso_<id del pagamento>`,
 *    creaTransazioneRimborso() `completata` e aggiornaQuotaRimborsata().
 *
 * Se Stripe rifiuta un rimborso ci si ferma: le quote gia' rimborsate restano
 * `rimborsata`, le altre restano `versata` e una nuova richiesta le riprova
 * (TC_5.3_3). La chiave di idempotenza legata al pagamento originario evita un
 * secondo rimborso della stessa quota se la richiesta si ripete (DG2).
 *
 * I passi 2-4 stanno in eseguiRimborsiPartita(), condivisa con il job di
 * KCK-361; qui restano il passo 1 e la traduzione dell'esito nella risposta.
 */
async function rimborsaQuote(
  accountId: string,
  partitaIdRichiesta: string,
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  const chiave = configurazione.chiaveSegretaStripe;

  // 1. Partita, organizzatore, stato.
  const partita = await dipendenze.leggiPartitaRimborso(partitaIdRichiesta);
  if (partita === null) {
    return rispondiErrore(
      404,
      "partita_non_trovata",
      "partita non trovata",
      origine,
    );
  }
  if (partita.organizzatoreId !== accountId) {
    return rispondiErrore(
      403,
      "attore_non_autorizzato",
      "solo l'organizzatore puo' chiedere il rimborso delle quote",
      origine,
    );
  }
  if (partita.stato !== "Annullata") {
    return rispondiErrore(
      409,
      "partita_non_annullata",
      "la partita non e' nello stato Annullata",
      origine,
    );
  }

  // 2-4. Quote versate, accredito, rimborsi: comuni al job di KCK-361.
  const esito = await eseguiRimborsiPartita(partita, chiave, dipendenze);
  switch (esito.esito) {
    case "nessuna_quota_versata":
      return rispondiErrore(
        409,
        "nessuna_quota_versata",
        "nessuna quota versata da rimborsare",
        origine,
      );
    case "rimborso_non_ammesso":
      return rispondiErrore(
        409,
        "rimborso_non_ammesso",
        "accredito gia' disposto al Gestore del Campo",
        origine,
      );
    case "rimborso_rifiutato":
      return rispostaRimborsoRifiutato(origine);
    case "rimborso_disposto":
      return rispondi(
        200,
        {
          esito: "rimborso_disposto",
          quote_rimborsate: esito.quoteRimborsate,
          totale: esito.totaleCentesimi / 100,
        },
        origine,
      );
  }
}

/**
 * Passi 2-4 del rimborso di una partita Annullata (RF_PAG_3, D6, D25), estratti
 * da rimborsaQuote perche' li usa anche il job di KCK-361: quote versate,
 * controllo dell'accredito al Gestore, rimborso su Stripe di ogni quota.
 *
 * Restituisce l'esito senza costruire la risposta HTTP: ciascuna azione lo
 * traduce a modo suo. Gli errori di rete o di Stripe diversi dal rifiuto
 * (ErroreStripe) e gli errori interni si propagano al chiamante.
 */
async function eseguiRimborsiPartita(
  partita: DatiPartitaRimborso,
  chiave: string,
  dipendenze: Dipendenze,
): Promise<EsitoRimborsiPartita> {
  // 2. Quote versate.
  const quote = await dipendenze.leggiQuoteVersatePartita(partita.id);
  if (quote.length === 0) {
    return { esito: "nessuna_quota_versata" };
  }

  // 3. Accredito gia' disposto al Gestore: il denaro non e' piu' sulla
  //    piattaforma e il RAD non dice come recuperarlo.
  if (partita.prenotazioneId !== null) {
    const accrediti = await dipendenze.leggiAccreditiPrenotazione(
      partita.prenotazioneId,
    );
    if (accrediti.some((transazione) => transazione.stato !== "fallita")) {
      return { esito: "rimborso_non_ammesso" };
    }
  }

  // 4. Rimborso di ogni quota. Gli importi vengono solo dal DB.
  let quoteRimborsate = 0;
  let totaleCentesimi = 0;
  for (const quota of quote) {
    const importo = Number(quota.importo);
    if (!Number.isFinite(importo)) {
      throw new Error("importo della quota non valido");
    }
    const importoCentesimi = Math.round(importo * 100);

    const sessione = await leggiSessioneCheckout(
      dipendenze.fetch,
      chiave,
      quota.riferimentoEsterno,
    );
    if (sessione.paymentIntent === null) {
      throw new Error("payment_intent mancante");
    }

    let rimborso;
    try {
      rimborso = await creaRimborsoStripe(dipendenze.fetch, chiave, {
        paymentIntent: sessione.paymentIntent,
        importoCentesimi,
        chiaveIdempotenza: `rimborso_${quota.pagamentoId}`,
      });
    } catch (errore) {
      // 400, 402 e 404: Stripe ha rifiutato il rimborso (TC_5.3_3), per esempio
      // pagamento gia' rimborsato o importo non ammesso. Rete, 5xx, chiave non
      // valida (401/403), conflitto di idempotenza (409) e limite di richieste
      // (429) restano ErroreStripe e diventano servizio_pagamento_non_disponibile.
      if (
        errore instanceof ErroreStripe && errore.stato !== null &&
        [400, 402, 404].includes(errore.stato)
      ) {
        return { esito: "rimborso_rifiutato" };
      }
      throw errore;
    }
    if (rimborso.status === "failed" || rimborso.status === "canceled") {
      return { esito: "rimborso_rifiutato" };
    }

    // Un conflitto vuol dire che lo stesso rimborso (stesso id Stripe, grazie
    // alla chiave di idempotenza) e' gia' registrato: si completa la quota.
    await dipendenze.creaTransazioneRimborso({
      quotaId: quota.quotaId,
      transazioneOriginariaId: quota.pagamentoId,
      importo,
      riferimentoEsterno: rimborso.id,
      dataEsito: dipendenze.adesso(),
    });
    await dipendenze.aggiornaQuotaRimborsata(quota.quotaId);
    quoteRimborsate += 1;
    totaleCentesimi += importoCentesimi;
  }

  return { esito: "rimborso_disposto", quoteRimborsate, totaleCentesimi };
}

/**
 * Azione `annulla_per_scadenza` (KCK-361, D6, D25 C13, RNF_PRE_3), chiamata ogni
 * 5 minuti dal job pg_cron con la chiave service role.
 *
 * Ordine delle chiamate (non c'e' sequence diagram):
 * 1. annullaPartitePerScadenza(): funzione SQL che porta ad Annullata le
 *    partite Completa con una quota da_versare scaduta e libera lo slot;
 * 2. leggiPartiteDaRimborsare(): al piu' MAX_PARTITE_PER_GIRO partite Annullata
 *    con quote versate e senza accredito disposto, comprese quelle di giri
 *    precedenti e quelle pagate dopo il termine (D6, D25, decisione dei PM su
 *    KCK-361);
 * 3. per ogni partita leggiPartitaRimborso() ed eseguiRimborsiPartita(), con la
 *    chiave Stripe `rimborso_<id del pagamento>` che evita doppi rimborsi.
 *
 * Un errore su una partita non ferma le altre: si logga l'id della partita e
 * l'esito, mai dati personali o chiavi. "Nessuna quota versata" non e' un
 * errore: la partita resta Annullata senza rimborsi (TC_5.3_2).
 */
async function annullaPerScadenza(
  configurazione: Configurazione,
  dipendenze: Dipendenze,
): Promise<Response> {
  const origine = configurazione.origineConsentita;
  const { annullaPartitePerScadenza, leggiPartiteDaRimborsare } = dipendenze;
  if (!annullaPartitePerScadenza || !leggiPartiteDaRimborsare) {
    console.error("pagamenti: annulla_per_scadenza senza dipendenze del DB");
    return rispondiErrore(500, "errore_interno", "errore interno", origine);
  }

  // 1. Annullamento e slot liberato: se fallisce il giro si ferma (500).
  const annullate = await annullaPartitePerScadenza();
  console.log(
    `pagamenti: annulla_per_scadenza partite annullate ${annullate.length}`,
  );

  // 2-3. Rimborsi, una partita alla volta.
  const daRimborsare = await leggiPartiteDaRimborsare(MAX_PARTITE_PER_GIRO);
  let partiteRimborsate = 0;
  let partiteConErrore = 0;
  for (const partitaId of daRimborsare) {
    try {
      const partita = await dipendenze.leggiPartitaRimborso(partitaId);
      if (partita === null || partita.stato !== "Annullata") {
        console.log(
          `pagamenti: annulla_per_scadenza partita ${partitaId} non piu' da rimborsare`,
        );
        continue;
      }
      const esito = await eseguiRimborsiPartita(
        partita,
        configurazione.chiaveSegretaStripe,
        dipendenze,
      );
      if (esito.esito === "rimborso_disposto") {
        partiteRimborsate += 1;
      } else if (esito.esito === "rimborso_rifiutato") {
        partiteConErrore += 1;
      }
      console.log(
        `pagamenti: annulla_per_scadenza partita ${partitaId} esito ${esito.esito}`,
      );
    } catch (errore) {
      partiteConErrore += 1;
      const dettaglio = errore instanceof ErroreStripe
        ? `errore Stripe (stato ${errore.stato ?? "rete"})`
        : `errore ${errore instanceof Error ? errore.name : ""}`;
      console.error(
        `pagamenti: annulla_per_scadenza partita ${partitaId} ${dettaglio}`,
      );
    }
  }

  return rispondi(
    200,
    {
      esito: "giro_completato",
      partite_annullate: annullate.length,
      partite_rimborsate: partiteRimborsate,
      partite_con_errore: partiteConErrore,
    },
    origine,
  );
}

/** Stripe ha rifiutato il rimborso: le quote non rimborsate restano versate. */
function rispostaRimborsoRifiutato(origine: string): Response {
  return rispondiErrore(
    502,
    "rimborso_rifiutato",
    "rimborso rifiutato dal servizio di pagamento",
    origine,
  );
}

/**
 * Legge la sessione di un pagamento in_attesa. Restituisce null se Stripe
 * risponde 404 con `error.code` = `resource_missing`: la sessione non esiste e
 * si tratta come scaduta (decisione dei PM su KCK-225). Ogni altro errore,
 * compreso un 404 con un altro codice, si propaga e diventa un 502.
 */
async function leggiSessioneSeEsiste(
  dipendenze: Dipendenze,
  chiave: string,
  idSessione: string,
): Promise<SessioneCheckout | null> {
  try {
    return await leggiSessioneCheckout(dipendenze.fetch, chiave, idSessione);
  } catch (errore) {
    if (
      errore instanceof ErroreStripe && errore.stato === 404 &&
      errore.codice === "resource_missing"
    ) {
      return null;
    }
    throw errore;
  }
}

/**
 * Risposta per una sessione gia' registrata e non scaduta: se e' aperta si
 * restituisce lo stesso URL; se e' completa non se ne crea un'altra e si attende
 * l'esito del webhook (KCK-231), per non addebitare due volte la Quota (DG2).
 */
function rispostaSessioneEsistente(
  sessione: SessioneCheckout,
  origine: string,
): Response {
  if (sessione.status === "complete") {
    return rispostaPagamentoInVerifica(origine);
  }
  return rispondi(200, { url: sessione.url }, origine);
}

/** Pagamento gia' completato su Stripe, in attesa del webhook di KCK-231. */
function rispostaPagamentoInVerifica(origine: string): Response {
  return rispondiErrore(
    409,
    "pagamento_in_verifica",
    "pagamento in verifica",
    origine,
  );
}

/** Richiesta concorrente in una situazione transitoria: si puo' riprovare. */
function rispostaPagamentoInCorso(origine: string): Response {
  return rispondiErrore(
    409,
    "pagamento_in_corso",
    "pagamento gia' in corso, riprova",
    origine,
  );
}

/** Header CORS: solo l'origine dell'app web, mai `*`. */
function intestazioniCors(origine: string): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": origine,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Vary": "Origin",
  };
}

/**
 * Codici stabili delle risposte di errore (decisione dei PM su KCK-225): l'app
 * decide cosa mostrare dal codice, non dal testo di `errore`. I testi per il
 * Giocatore sono di KCK-214.
 */
type CodiceErrore =
  | "richiesta_non_valida"
  | "metodo_non_ammesso"
  | "azione_non_valida"
  | "non_autenticato"
  | "non_gestore"
  | "quota_non_trovata"
  | "prenotazione_non_trovata"
  | "attore_non_autorizzato"
  | "non_iscritto"
  | "partita_non_completa"
  | "partita_non_confermata"
  | "termine_scaduto"
  | "quota_gia_versata"
  | "quota_rimborsata"
  | "pagamento_in_verifica"
  | "pagamento_in_corso"
  | "quote_non_versate"
  | "gestore_non_collegato"
  | "accredito_gia_disposto"
  | "partita_non_trovata"
  | "partita_non_annullata"
  | "nessuna_quota_versata"
  | "rimborso_rifiutato"
  | "rimborso_non_ammesso"
  | "servizio_pagamento_non_disponibile"
  | "configurazione_non_valida"
  | "errore_interno";

/** Risposta di errore: `codice` stabile accanto al testo `errore`. */
function rispondiErrore(
  stato: number,
  codice: CodiceErrore,
  errore: string,
  origine: string | null,
): Response {
  return rispondi(stato, { codice, errore }, origine);
}

/** Risposta JSON con gli header CORS (assenti se la configurazione non e' valida). */
function rispondi(
  stato: number,
  corpo: Record<string, unknown>,
  origine: string | null,
): Response {
  return new Response(JSON.stringify(corpo), {
    status: stato,
    headers: {
      "Content-Type": "application/json",
      ...(origine === null ? {} : intestazioniCors(origine)),
    },
  });
}

/**
 * Dipendenze reali: client Supabase con il service role (le scritture su
 * transazione e gestore_campo non sono concesse al client dalle policy RLS) e
 * `fetch` vero verso Stripe. SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY li fornisce
 * il runtime delle Edge Functions.
 */
function creaDipendenzeSupabase(): Dipendenze {
  const url = Deno.env.get("SUPABASE_URL");
  const chiaveServizio = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !chiaveServizio) {
    throw new Error("SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY mancanti");
  }
  const db = createClient(url, chiaveServizio, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  return {
    env: (nome) => Deno.env.get(nome),
    fetch: (input, init) => fetch(input, init),
    adesso: () => new Date(),

    async leggiUtente(token) {
      const { data, error } = await db.auth.getUser(token);
      return error || !data.user ? null : data.user.id;
    },

    async leggiQuota(quotaId) {
      const { data, error } = await db
        .from("quota")
        .select(
          "id, importo, stato_versamento, termine_versamento, " +
            "partecipazione!inner(giocatore_id, risposta_stato, partita!inner(id, stato))",
        )
        .eq("id", quotaId)
        .maybeSingle();
      if (error) throw new Error(`leggiQuota: ${error.code}`);
      if (!data) return null;
      // deno-lint-ignore no-explicit-any
      const riga = data as any;
      return {
        id: riga.id,
        importo: riga.importo,
        statoVersamento: riga.stato_versamento,
        termineVersamento: riga.termine_versamento,
        giocatoreId: riga.partecipazione.giocatore_id,
        rispostaStato: riga.partecipazione.risposta_stato,
        partitaId: riga.partecipazione.partita.id,
        statoPartita: riga.partecipazione.partita.stato,
      };
    },

    async leggiPagamentiQuota(quotaId) {
      const { data, error } = await db
        .from("transazione")
        .select("id, stato, riferimento_esterno")
        .eq("quota_id", quotaId)
        .eq("tipo", "pagamento");
      if (error) throw new Error(`leggiPagamentiQuota: ${error.code}`);
      return (data ?? []).map((t) => ({
        id: t.id as string,
        stato: t.stato as string,
        riferimentoEsterno: t.riferimento_esterno as string,
      }));
    },

    async creaTransazione(dati) {
      const { error } = await db.from("transazione").insert({
        quota_id: dati.quotaId,
        tipo: "pagamento",
        importo: dati.importo,
        stato: "in_attesa",
        riferimento_esterno: dati.riferimentoEsterno,
      });
      if (error?.code === "23505") return "conflitto";
      if (error) throw new Error(`creaTransazione: ${error.code}`);
      return "creata";
    },

    async segnaTransazioneFallita(transazioneId, dataEsito) {
      const { error } = await db
        .from("transazione")
        .update({ stato: "fallita", data_esito: dataEsito.toISOString() })
        .eq("id", transazioneId)
        .eq("stato", "in_attesa");
      if (error) throw new Error(`segnaTransazioneFallita: ${error.code}`);
    },

    async leggiEventoWebhook(eventId) {
      const { data, error } = await db
        .from("eventi_webhook_stripe")
        .select("event_id")
        .eq("event_id", eventId)
        .maybeSingle();
      if (error) throw new Error(`leggiEventoWebhook: ${error.code}`);
      return data !== null;
    },

    async leggiTransazionePerRiferimento(riferimentoEsterno) {
      const { data, error } = await db
        .from("transazione")
        .select("id, stato, quota_id")
        .eq("riferimento_esterno", riferimentoEsterno)
        .eq("tipo", "pagamento")
        .maybeSingle();
      if (error) {
        throw new Error(`leggiTransazionePerRiferimento: ${error.code}`);
      }
      return data
        ? {
          id: data.id as string,
          stato: data.stato as string,
          quotaId: (data.quota_id as string | null) ?? null,
        }
        : null;
    },

    async leggiQuotaWebhook(quotaId) {
      const { data, error } = await db
        .from("quota")
        .select("id, stato_versamento")
        .eq("id", quotaId)
        .maybeSingle();
      if (error) throw new Error(`leggiQuotaWebhook: ${error.code}`);
      return data
        ? {
          id: data.id as string,
          statoVersamento: data.stato_versamento as string,
        }
        : null;
    },

    async aggiornaTransazioneWebhook(transazioneId, stato, dataEsito) {
      const statiAggiornabili = stato === "completata"
        ? ["in_attesa", "fallita"]
        : ["in_attesa"];
      const { data, error } = await db
        .from("transazione")
        .update({ stato, data_esito: dataEsito.toISOString() })
        .eq("id", transazioneId)
        .in("stato", statiAggiornabili)
        .select("id")
        .maybeSingle();
      if (error) throw new Error(`aggiornaTransazioneWebhook: ${error.code}`);
      return data !== null;
    },

    async aggiornaQuotaWebhook(quotaId) {
      const { data, error } = await db
        .from("quota")
        .update({ stato_versamento: "versata" })
        .eq("id", quotaId)
        .neq("stato_versamento", "versata")
        .select("id")
        .maybeSingle();
      if (error) throw new Error(`aggiornaQuotaWebhook: ${error.code}`);
      return data !== null;
    },

    async registraEventoWebhook(dati) {
      const { error } = await db.from("eventi_webhook_stripe").insert({
        event_id: dati.eventId,
        tipo: dati.tipo,
        riferimento_esterno: dati.riferimentoEsterno,
      });
      if (error?.code === "23505") return "conflitto";
      if (error) throw new Error(`registraEventoWebhook: ${error.code}`);
      return "registrato";
    },

    async leggiGestoreCampo(accountId) {
      const { data, error } = await db
        .from("gestore_campo")
        .select("id_account_pagamenti")
        .eq("account_id", accountId)
        .maybeSingle();
      if (error) throw new Error(`leggiGestoreCampo: ${error.code}`);
      return data
        ? {
          idAccountPagamenti: (data.id_account_pagamenti as string | null) ??
            null,
        }
        : null;
    },

    async salvaIdAccountPagamenti(accountId, idAccountPagamenti) {
      const { error } = await db
        .from("gestore_campo")
        .update({ id_account_pagamenti: idAccountPagamenti })
        .eq("account_id", accountId);
      if (error) throw new Error(`salvaIdAccountPagamenti: ${error.code}`);
    },

    /**
     * Legge prenotazione, partita e campo per usare i dati autorevoli
     * necessari all'accredito e verificare chi è autorizzato.
     */
    async leggiPrenotazioneAccredito(prenotazioneId) {
      const { data, error } = await db
        .from("prenotazione")
        .select(
          "id, partita_id, netto_gestore, " +
            "campo!inner(gestore_campo_id, gestore_campo!inner(id_account_pagamenti)), " +
            "partita!inner(stato, giocatore_id)",
        )
        .eq("id", prenotazioneId)
        .maybeSingle();
      if (error) throw new Error(`leggiPrenotazioneAccredito: ${error.code}`);
      if (!data) return null;
      const riga = data as unknown as {
        id: string;
        partita_id: string;
        netto_gestore: unknown;
        campo: {
          gestore_campo_id: string;
          gestore_campo: { id_account_pagamenti: string | null };
        };
        partita: { stato: string; giocatore_id: string };
      };
      return {
        id: riga.id,
        partitaId: riga.partita_id,
        nettoGestore: riga.netto_gestore,
        statoPartita: riga.partita.stato,
        organizzatoreId: riga.partita.giocatore_id,
        gestoreCampoId: riga.campo.gestore_campo_id,
        idAccountPagamenti: riga.campo.gestore_campo.id_account_pagamenti,
      };
    },

    /**
     * Verifica che l'utente abbia una partecipazione confermata alla partita,
     * così solo un partecipante effettivo può richiedere l'accredito.
     */
    async utentePartecipanteConfermato(partitaId, accountId) {
      const { data, error } = await db
        .from("partecipazione")
        .select("giocatore_id")
        .eq("partita_id", partitaId)
        .eq("giocatore_id", accountId)
        .eq("risposta_stato", "confermata")
        .maybeSingle();
      if (error) {
        throw new Error(`utentePartecipanteConfermato: ${error.code}`);
      }
      return data !== null;
    },

    /**
     * Controlla che esistano quote e che siano tutte versate, evitando
     * l'accredito prima del completamento dei pagamenti della partita.
     */
    async tutteLeQuoteVersate(partitaId) {
      const { data, error } = await db
        .from("quota")
        .select("id, stato_versamento, partecipazione!inner(partita_id)")
        .eq("partecipazione.partita_id", partitaId);
      if (error) throw new Error(`tutteLeQuoteVersate: ${error.code}`);
      return data.length > 0 &&
        data.every((quota) => quota.stato_versamento === "versata");
    },

    /**
     * Legge gli accrediti già registrati per la prenotazione per impedire
     * che una nuova richiesta disponga un transfer duplicato.
     */
    async leggiAccreditiPrenotazione(prenotazioneId) {
      const { data, error } = await db
        .from("transazione")
        .select("id, stato, riferimento_esterno")
        .eq("prenotazione_id", prenotazioneId)
        .eq("tipo", "accredito");
      if (error) throw new Error(`leggiAccreditiPrenotazione: ${error.code}`);
      return data.map((transazione) => ({
        id: transazione.id as string,
        stato: transazione.stato as string,
        riferimentoEsterno: transazione.riferimento_esterno as string,
      }));
    },

    /**
     * Registra l'esito del transfer nel database e segnala i conflitti
     * univoci per non registrare due volte lo stesso accredito.
     */
    async creaTransazioneAccredito(dati) {
      const { error } = await db.from("transazione").insert({
        prenotazione_id: dati.prenotazioneId,
        gestore_campo_id: dati.gestoreCampoId,
        tipo: "accredito",
        importo: dati.importo,
        stato: "completata",
        riferimento_esterno: dati.riferimentoEsterno,
        data_esito: dati.dataEsito.toISOString(),
      });
      if (error?.code === "23505") return "conflitto";
      if (error) throw new Error(`creaTransazioneAccredito: ${error.code}`);
      return "creata";
    },

    /**
     * Legge stato e organizzatore della partita e la sua prenotazione, per
     * autorizzare il rimborso e controllare gli accrediti gia' disposti.
     */
    async leggiPartitaRimborso(partitaId) {
      const { data, error } = await db
        .from("partita")
        .select("id, stato, giocatore_id")
        .eq("id", partitaId)
        .maybeSingle();
      if (error) throw new Error(`leggiPartitaRimborso: ${error.code}`);
      if (!data) return null;
      const prenotazione = await db
        .from("prenotazione")
        .select("id")
        .eq("partita_id", partitaId)
        .maybeSingle();
      if (prenotazione.error) {
        throw new Error(`leggiPartitaRimborso: ${prenotazione.error.code}`);
      }
      return {
        id: data.id as string,
        stato: data.stato as string,
        organizzatoreId: data.giocatore_id as string,
        prenotazioneId: (prenotazione.data?.id as string | undefined) ?? null,
      };
    },

    /**
     * Legge le quote `versata` della partita con il loro pagamento
     * `completata`. Una quota versata senza pagamento completato e' un guasto
     * dei dati: ci si ferma prima di chiamare Stripe.
     */
    async leggiQuoteVersatePartita(partitaId) {
      const { data, error } = await db
        .from("quota")
        .select(
          "id, importo, partecipazione!inner(partita_id), " +
            "transazione(id, tipo, stato, riferimento_esterno)",
        )
        .eq("partecipazione.partita_id", partitaId)
        .eq("stato_versamento", "versata");
      if (error) throw new Error(`leggiQuoteVersatePartita: ${error.code}`);
      // deno-lint-ignore no-explicit-any
      return (data ?? []).map((riga: any) => {
        // deno-lint-ignore no-explicit-any
        const pagamento = (riga.transazione ?? []).find((t: any) =>
          t.tipo === "pagamento" && t.stato === "completata"
        );
        if (!pagamento) {
          throw new Error("leggiQuoteVersatePartita: pagamento mancante");
        }
        return {
          quotaId: riga.id as string,
          importo: riga.importo,
          pagamentoId: pagamento.id as string,
          riferimentoEsterno: pagamento.riferimento_esterno as string,
        };
      });
    },

    /** Registra il rimborso collegato al pagamento originario (D25). */
    async creaTransazioneRimborso(dati) {
      const { error } = await db.from("transazione").insert({
        quota_id: dati.quotaId,
        transazione_originaria_id: dati.transazioneOriginariaId,
        tipo: "rimborso",
        importo: dati.importo,
        stato: "completata",
        riferimento_esterno: dati.riferimentoEsterno,
        data_esito: dati.dataEsito.toISOString(),
      });
      if (error?.code === "23505") return "conflitto";
      if (error) throw new Error(`creaTransazioneRimborso: ${error.code}`);
      return "creata";
    },

    async aggiornaQuotaRimborsata(quotaId) {
      const { error } = await db
        .from("quota")
        .update({ stato_versamento: "rimborsata" })
        .eq("id", quotaId)
        .eq("stato_versamento", "versata");
      if (error) throw new Error(`aggiornaQuotaRimborsata: ${error.code}`);
    },

    /** Funzione SQL di KCK-361: annulla le partite scadute e ne libera lo slot. */
    async annullaPartitePerScadenza() {
      const { data, error } = await db.rpc("annulla_partite_per_scadenza");
      if (error) throw new Error(`annullaPartitePerScadenza: ${error.code}`);
      return (data ?? []) as string[];
    },

    /** Funzione SQL di KCK-361: partite Annullata con quote da rimborsare. */
    async leggiPartiteDaRimborsare(limite) {
      const { data, error } = await db.rpc("partite_annullate_da_rimborsare", {
        p_limite: limite,
      });
      if (error) throw new Error(`leggiPartiteDaRimborsare: ${error.code}`);
      return (data ?? []) as string[];
    },
  };
}

// Avvio del server solo quando il file e' il modulo principale: i test importano
// gestisciRichiesta senza aprire porte.
if (import.meta.main) {
  const dipendenze = creaDipendenzeSupabase();
  Deno.serve((req) => gestisciRichiesta(req, dipendenze));
}
