// Chiamate alla REST API di Stripe (modalita' test) usate dalla Edge Function
// `pagamenti` (KCK-225).
//
// Perche' un file a parte: e' l'unico punto del server che parla con Stripe
// (DG1 Sicurezza dei dati di pagamento, SDD v1.4 §1.2 e §3.3). La chiave segreta
// arriva come parametro e non esce mai da qui: non compare in errori, log o
// risposte. Si usa solo `fetch`, senza librerie (decisione dei PM su KCK-225).
// Il `fetch` e' iniettato per poter sostituire Stripe con un finto nei test.

/** Firma di `fetch`, iniettabile nei test. */
export type Fetch = (
  input: string | URL | Request,
  init?: RequestInit,
) => Promise<Response>;

/** Indirizzo base della REST API di Stripe. */
const BASE_STRIPE = "https://api.stripe.com/v1";

/**
 * Errore di una chiamata a Stripe.
 *
 * `stato` e' lo status HTTP della risposta, oppure null se la chiamata non e'
 * arrivata a Stripe (rete interrotta, E2 di UC_PAG_1). `codice` e' SOLO
 * `error.code` della risposta di Stripe (es. `resource_missing`), che serve a
 * riconoscere una sessione che Stripe non trova (decisione dei PM su KCK-225):
 * `error.message` e il resto del corpo non vengono mai conservati. Il messaggio e'
 * generico di proposito: il corpo della risposta non arriva al client.
 */
export class ErroreStripe extends Error {
  constructor(
    readonly stato: number | null,
    readonly codice: string | null = null,
  ) {
    super(
      stato === null
        ? "Stripe non raggiungibile"
        : `Stripe ha risposto con stato ${stato}`,
    );
    this.name = "ErroreStripe";
  }
}

/** Stato di una Checkout Session, come lo restituisce Stripe. */
export type StatoSessioneCheckout = "open" | "complete" | "expired";

/** Dati di una Checkout Session usati dalla Edge Function. */
export interface SessioneCheckout {
  id: string;
  url: string | null;
  status: StatoSessioneCheckout;
  /**
   * PaymentIntent creato dalla sessione completata: serve al rimborso
   * (RF_PAG_3, KCK-323). Null finche' il Giocatore non ha pagato.
   */
  paymentIntent: string | null;
}

/** Dati del rimborso Stripe di una Quota (RF_PAG_3). */
export interface RimborsoStripe {
  id: string;
  /** Stato del refund su Stripe: succeeded, pending, failed, canceled... */
  status: string;
}

/** Dati del transfer Stripe destinato al Gestore del Campo. */
export interface TransferAccredito {
  id: string;
}

/**
 * Esegue una richiesta verso Stripe e restituisce il JSON della risposta.
 *
 * I parametri vanno in `application/x-www-form-urlencoded`, il formato della
 * REST API di Stripe. Se c'e' una chiave di idempotenza la manda nell'header
 * `Idempotency-Key`, cosi' una richiesta ripetuta non crea un secondo oggetto
 * (DG2 Integrita' delle transazioni di pagamento). Un'eccezione di `fetch` o una
 * risposta non 2xx diventano un ErroreStripe.
 */
async function chiamaStripe(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  metodo: "GET" | "POST",
  percorso: string,
  parametri?: Record<string, string>,
  chiaveIdempotenza?: string,
): Promise<Record<string, unknown>> {
  const intestazioni: Record<string, string> = {
    Authorization: `Bearer ${chiaveSegreta}`,
  };
  let corpo: string | undefined;
  if (parametri !== undefined) {
    intestazioni["Content-Type"] = "application/x-www-form-urlencoded";
    corpo = new URLSearchParams(parametri).toString();
  }
  if (chiaveIdempotenza !== undefined) {
    intestazioni["Idempotency-Key"] = chiaveIdempotenza;
  }

  let risposta: Response;
  try {
    risposta = await fetchStripe(`${BASE_STRIPE}${percorso}`, {
      method: metodo,
      headers: intestazioni,
      body: corpo,
    });
  } catch {
    // Rete interrotta: non si sa nulla dell'esito, nessuna transazione completata.
    throw new ErroreStripe(null);
  }

  if (!risposta.ok) {
    // Del corpo si tiene solo error.code; se non e' JSON o manca resta null.
    let codice: string | null = null;
    try {
      const json = await risposta.json() as { error?: { code?: unknown } };
      if (typeof json?.error?.code === "string") codice = json.error.code;
    } catch {
      codice = null;
    }
    throw new ErroreStripe(risposta.status, codice);
  }
  try {
    return await risposta.json() as Record<string, unknown>;
  } catch {
    throw new ErroreStripe(risposta.status);
  }
}

/**
 * Crea la Checkout Session per versare una Quota (RF_PAG_1, UC_PAG_1).
 *
 * L'importo e' gia' in centesimi e calcolato dal server. Il pagamento e' incassato
 * dalla piattaforma (separate charges and transfers, niente `on_behalf_of`):
 * l'accredito al Gestore arriva dopo con un transfer (RF_PAG_2, D26), per questo
 * `transfer_group` e' l'id della partita. `metadata.quota_id` serve al webhook di
 * KCK-231 per ritrovare la Quota.
 */
export async function creaSessioneCheckout(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  dati: {
    importoCentesimi: number;
    quotaId: string;
    partitaId: string;
    urlSuccesso: string;
    urlAnnullamento: string;
    chiaveIdempotenza: string;
  },
): Promise<SessioneCheckout> {
  const json = await chiamaStripe(
    fetchStripe,
    chiaveSegreta,
    "POST",
    "/checkout/sessions",
    {
      "mode": "payment",
      "line_items[0][quantity]": "1",
      "line_items[0][price_data][currency]": "eur",
      "line_items[0][price_data][unit_amount]": String(dati.importoCentesimi),
      "line_items[0][price_data][product_data][name]": "Quota partita Kickly",
      "success_url": dati.urlSuccesso,
      "cancel_url": dati.urlAnnullamento,
      "metadata[quota_id]": dati.quotaId,
      "payment_intent_data[transfer_group]": dati.partitaId,
    },
    dati.chiaveIdempotenza,
  );
  return leggiSessione(json);
}

/**
 * Legge lo stato di una Checkout Session gia' creata.
 *
 * Serve quando la Quota ha gia' un pagamento `in_attesa`: secondo lo stato della
 * sessione si riusa l'URL, si attende il webhook o se ne crea una nuova (decisione
 * dei PM su KCK-225).
 */
export async function leggiSessioneCheckout(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  idSessione: string,
): Promise<SessioneCheckout> {
  const json = await chiamaStripe(
    fetchStripe,
    chiaveSegreta,
    "GET",
    `/checkout/sessions/${encodeURIComponent(idSessione)}`,
  );
  return leggiSessione(json);
}

/**
 * Dispone il transfer Stripe al Gestore per la prenotazione indicata (RF_PAG_2).
 *
 * L'importo netto e l'account destinatario sono letti dal server. La chiave
 * stabile per prenotazione fa restituire a Stripe lo stesso transfer se una
 * richiesta viene ripetuta, evitando un secondo accredito (DG2).
 */
export async function disponiTransferAccredito(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  dati: {
    importoCentesimi: number;
    idAccountPagamenti: string;
    partitaId: string;
    chiaveIdempotenza: string;
  },
): Promise<TransferAccredito> {
  const json = await chiamaStripe(
    fetchStripe,
    chiaveSegreta,
    "POST",
    "/transfers",
    {
      amount: String(dati.importoCentesimi),
      currency: "eur",
      destination: dati.idAccountPagamenti,
      transfer_group: dati.partitaId,
    },
    dati.chiaveIdempotenza,
  );
  if (typeof json.id !== "string") {
    throw new ErroreStripe(null);
  }
  return { id: json.id };
}

/**
 * Rimborsa il pagamento di una Quota versata (RF_PAG_3, KCK-323).
 *
 * Il rimborso si crea sul PaymentIntent della Checkout Session del pagamento
 * originario, con l'importo letto dal server. La chiave di idempotenza e'
 * legata alla Transazione di pagamento (`rimborso_<id>`): una richiesta
 * ripetuta restituisce lo stesso refund e la Quota non si rimborsa due volte
 * (DG2). I tempi di accredito al Giocatore (RNF_PRE_3) sono quelli di Stripe.
 */
export async function creaRimborsoStripe(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  dati: {
    paymentIntent: string;
    importoCentesimi: number;
    chiaveIdempotenza: string;
  },
): Promise<RimborsoStripe> {
  const json = await chiamaStripe(
    fetchStripe,
    chiaveSegreta,
    "POST",
    "/refunds",
    {
      payment_intent: dati.paymentIntent,
      amount: String(dati.importoCentesimi),
    },
    dati.chiaveIdempotenza,
  );
  if (typeof json.id !== "string" || typeof json.status !== "string") {
    throw new ErroreStripe(null);
  }
  return { id: json.id, status: json.status };
}

/**
 * Collega l'account Stripe del Gestore del Campo (D3) e restituisce l'URL
 * dell'onboarding ospitato da Stripe.
 *
 * Se il Gestore non ha ancora un account (`idAccountPagamenti` vuoto) lo crea con
 * POST /v1/accounts e lo fa salvare con `salvaIdAccount` SUBITO, prima di chiedere
 * il link: se poi il link fallisce l'account non resta orfano e al tentativo
 * successivo si riusa. La chiave di idempotenza la calcola il chiamante
 * (`onboarding_<account_id>_<finestra>`, vedi index.ts): evita un secondo account
 * se la stessa richiesta viene ripetuta nella stessa finestra.
 *
 * Perche' i `controller` e non `type=express`: Stripe indica `type` come
 * parametro dei tipi di account legacy; i controller sono l'equivalente per le
 * piattaforme nuove. Con Dashboard Express, commissioni e perdite a carico della
 * piattaforma e requisiti raccolti da Stripe si ottiene lo stesso comportamento di
 * un account Express. Si chiede solo la capability `transfers`, l'unica che serve
 * per separate charges and transfers (la piattaforma incassa, il Gestore riceve il
 * transfer). Documentazione:
 * - https://docs.stripe.com/connect/express-accounts
 * - https://docs.stripe.com/connect/account-capabilities
 * - https://docs.stripe.com/connect/separate-charges-and-transfers
 */
export async function collegaAccountGestore(
  fetchStripe: Fetch,
  chiaveSegreta: string,
  dati: {
    idAccountPagamenti: string | null;
    urlRitorno: string;
    urlAggiornamento: string;
    chiaveIdempotenza: string;
    salvaIdAccount: (idAccountPagamenti: string) => Promise<void>;
  },
): Promise<{ idAccountPagamenti: string; url: string }> {
  let idAccountPagamenti = dati.idAccountPagamenti;
  if (idAccountPagamenti === null) {
    const account = await chiamaStripe(
      fetchStripe,
      chiaveSegreta,
      "POST",
      "/accounts",
      {
        "country": "IT",
        "controller[stripe_dashboard][type]": "express",
        "controller[fees][payer]": "application",
        "controller[losses][payments]": "application",
        "controller[requirement_collection]": "stripe",
        "capabilities[transfers][requested]": "true",
      },
      dati.chiaveIdempotenza,
    );
    if (typeof account.id !== "string") {
      throw new ErroreStripe(null);
    }
    idAccountPagamenti = account.id;
    await dati.salvaIdAccount(idAccountPagamenti);
  }

  const link = await chiamaStripe(
    fetchStripe,
    chiaveSegreta,
    "POST",
    "/account_links",
    {
      "account": idAccountPagamenti,
      "refresh_url": dati.urlAggiornamento,
      "return_url": dati.urlRitorno,
      "type": "account_onboarding",
    },
  );
  if (typeof link.url !== "string") {
    throw new ErroreStripe(null);
  }
  return { idAccountPagamenti, url: link.url };
}

/** Estrae dal JSON di Stripe i campi della Checkout Session usati qui. */
function leggiSessione(json: Record<string, unknown>): SessioneCheckout {
  const stato = json.status;
  if (
    typeof json.id !== "string" ||
    (stato !== "open" && stato !== "complete" && stato !== "expired")
  ) {
    throw new ErroreStripe(null);
  }
  // payment_intent e' un id, oppure un oggetto se la risposta e' espansa.
  const intent = json.payment_intent as unknown;
  let paymentIntent: string | null = null;
  if (typeof intent === "string") {
    paymentIntent = intent;
  } else if (
    typeof intent === "object" && intent !== null &&
    typeof (intent as { id?: unknown }).id === "string"
  ) {
    paymentIntent = (intent as { id: string }).id;
  }
  return {
    id: json.id,
    url: typeof json.url === "string" ? json.url : null,
    status: stato,
    paymentIntent,
  };
}
