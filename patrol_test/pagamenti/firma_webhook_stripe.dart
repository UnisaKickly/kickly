// Supporto dei test di sistema dei pagamenti: firma e invio di un webhook
// Stripe alla Edge Function `pagamenti` del backend LOCALE.
//
// Serve a riprodurre l'esito del fornitore esterno (TC_5.1_5, TC_5.1_7) senza
// guidare la pagina di Checkout, che si apre nel browser e non e' controllabile
// dall'app: il test fa quello che farebbe Stripe, cioe' consegna alla funzione
// un evento firmato con il segreto del webhook (STRIPE_WEBHOOK_SECRET della
// funzione, stesso valore di KICKLY_TEST_STRIPE_WEBHOOK_SECRET nel config
// locale fuori dalla repo).
//
// La firma e' quella di Stripe: header `Stripe-Signature: t=<secondi>,v1=<hex>`,
// con v1 = HMAC-SHA256(segreto, "<t>.<corpo>"). L'HMAC e' calcolato qui sotto
// perche' `crypto` e' solo una dipendenza transitiva (usarla direttamente
// farebbe scattare depend_on_referenced_packages) e una nuova dipendenza in
// pubspec.yaml va chiesta ai PM.
import 'dart:convert';
import 'dart:io';

const int _maschera32 = 0xFFFFFFFF;

const List<int> _costantiRound = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, //
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

/// Rotazione a destra di [x] (32 bit senza segno) di [n] posizioni.
int _ruota(int x, int n) => ((x >> n) | (x << (32 - n))) & _maschera32;

/// SHA-256 di [messaggio] (FIPS 180-4).
List<int> sha256(List<int> messaggio) {
  final int lunghezzaBit = messaggio.length * 8;
  final List<int> m = [...messaggio, 0x80];
  while (m.length % 64 != 56) {
    m.add(0);
  }
  for (int i = 7; i >= 0; i--) {
    m.add((lunghezzaBit >> (8 * i)) & 0xff);
  }

  final List<int> h = [
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  final List<int> w = List<int>.filled(64, 0);
  for (int blocco = 0; blocco < m.length; blocco += 64) {
    for (int t = 0; t < 16; t++) {
      final int i = blocco + 4 * t;
      w[t] = (m[i] << 24) | (m[i + 1] << 16) | (m[i + 2] << 8) | m[i + 3];
    }
    for (int t = 16; t < 64; t++) {
      final int s0 =
          _ruota(w[t - 15], 7) ^ _ruota(w[t - 15], 18) ^ (w[t - 15] >> 3);
      final int s1 =
          _ruota(w[t - 2], 17) ^ _ruota(w[t - 2], 19) ^ (w[t - 2] >> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & _maschera32;
    }

    int a = h[0], b = h[1], c = h[2], d = h[3];
    int e = h[4], f = h[5], g = h[6], k = h[7];
    for (int t = 0; t < 64; t++) {
      final int sigma1 = _ruota(e, 6) ^ _ruota(e, 11) ^ _ruota(e, 25);
      final int scelta = (e & f) ^ ((~e & _maschera32) & g);
      final int temp1 =
          (k + sigma1 + scelta + _costantiRound[t] + w[t]) & _maschera32;
      final int sigma0 = _ruota(a, 2) ^ _ruota(a, 13) ^ _ruota(a, 22);
      final int maggioranza = (a & b) ^ (a & c) ^ (b & c);
      final int temp2 = (sigma0 + maggioranza) & _maschera32;
      k = g;
      g = f;
      f = e;
      e = (d + temp1) & _maschera32;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & _maschera32;
    }
    h[0] = (h[0] + a) & _maschera32;
    h[1] = (h[1] + b) & _maschera32;
    h[2] = (h[2] + c) & _maschera32;
    h[3] = (h[3] + d) & _maschera32;
    h[4] = (h[4] + e) & _maschera32;
    h[5] = (h[5] + f) & _maschera32;
    h[6] = (h[6] + g) & _maschera32;
    h[7] = (h[7] + k) & _maschera32;
  }

  final List<int> digest = [];
  for (final int parola in h) {
    for (int i = 3; i >= 0; i--) {
      digest.add((parola >> (8 * i)) & 0xff);
    }
  }
  return digest;
}

/// HMAC-SHA256 (RFC 2104) di [messaggio] con [chiave].
List<int> hmacSha256(List<int> chiave, List<int> messaggio) {
  List<int> k = chiave;
  if (k.length > 64) {
    k = sha256(k);
  }
  k = [...k, ...List<int>.filled(64 - k.length, 0)];
  final List<int> interno = [for (final int b in k) b ^ 0x36];
  final List<int> esterno = [for (final int b in k) b ^ 0x5c];
  return sha256([
    ...esterno,
    ...sha256([...interno, ...messaggio]),
  ]);
}

/// Valore dell'header `Stripe-Signature` per [corpo], firmato con [segreto].
String intestazioneFirmaStripe({
  required String corpo,
  required String segreto,
  required int timestamp,
}) {
  final List<int> firma = hmacSha256(
    utf8.encode(segreto),
    utf8.encode('$timestamp.$corpo'),
  );
  final String esadecimale = [
    for (final int b in firma) b.toRadixString(16).padLeft(2, '0'),
  ].join();
  return 't=$timestamp,v1=$esadecimale';
}

/// Ora del backend locale, letta dall'header `Date` di una sua risposta.
///
/// La funzione rifiuta le firme piu' vecchie di cinque minuti rispetto al suo
/// orologio: se l'orologio dell'emulatore va fuori sincrono rispetto al PC, il
/// timestamp preso dall'emulatore farebbe fallire il test per un motivo che non
/// c'entra. In caso di errore si ripiega sull'orologio locale.
Future<DateTime> oraDelBackend(String urlSupabase, String chiave) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest richiesta = await client.getUrl(
      Uri.parse('$urlSupabase/auth/v1/health'),
    );
    richiesta.headers.set('apikey', chiave);
    final HttpClientResponse risposta = await richiesta.close();
    await risposta.drain<void>();
    final String? data = risposta.headers.value(HttpHeaders.dateHeader);
    if (data != null) {
      return HttpDate.parse(data);
    }
  } on Object {
    // Si usa l'orologio locale.
  } finally {
    client.close(force: true);
  }
  return DateTime.now().toUtc();
}

/// Consegna a `pagamenti` l'evento Stripe [evento], firmato con [segreto], e
/// restituisce lo stato HTTP della risposta (200 = evento ricevuto).
Future<int> inviaWebhookStripe({
  required String urlSupabase,
  required String chiaveApi,
  required String segreto,
  required Map<String, dynamic> evento,
}) async {
  final String corpo = jsonEncode(evento);
  final DateTime adesso = await oraDelBackend(urlSupabase, chiaveApi);
  final String firma = intestazioneFirmaStripe(
    corpo: corpo,
    segreto: segreto,
    timestamp: adesso.millisecondsSinceEpoch ~/ 1000,
  );
  final List<int> byteCorpo = utf8.encode(corpo);

  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest richiesta = await client.postUrl(
      Uri.parse('$urlSupabase/functions/v1/pagamenti'),
    );
    richiesta.headers
      ..set(HttpHeaders.contentTypeHeader, 'application/json')
      ..set('stripe-signature', firma)
      ..contentLength = byteCorpo.length;
    richiesta.add(byteCorpo);
    final HttpClientResponse risposta = await richiesta.close();
    await risposta.drain<void>();
    return risposta.statusCode;
  } finally {
    client.close(force: true);
  }
}

/// Evento Stripe su una Checkout Session, nella forma letta dalla funzione.
///
/// [tipo] e' per esempio `checkout.session.completed` o
/// `checkout.session.async_payment_failed`; [quotaId] finisce nei metadata,
/// come li scrive la funzione quando crea la sessione.
Map<String, dynamic> eventoCheckoutStripe({
  required String tipo,
  required String sessioneId,
  required String quotaId,
  bool pagata = true,
}) {
  return {
    'id': 'evt_test_${DateTime.now().microsecondsSinceEpoch}',
    'object': 'event',
    'type': tipo,
    'data': {
      'object': {
        'object': 'checkout.session',
        'id': sessioneId,
        'payment_status': pagata ? 'paid' : 'unpaid',
        'metadata': {'quota_id': quotaId},
      },
    },
  };
}
