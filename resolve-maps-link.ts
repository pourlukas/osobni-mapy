// Supabase Edge Function „resolve-maps-link“
// Rozbalí zkrácený odkaz z Google Map (maps.app.goo.gl) na dlouhý odkaz,
// ze kterého aplikace vyčte název a souřadnice místa.
// Prohlížeč to sám udělat nemůže – Google přesměrování mezi weby blokuje.

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });

// Povolené jsou jen odkazy Googlu – funkce nesmí sloužit jako otevřený proxy server
const SHORT_LINK = /^https:\/\/(maps\.app\.goo\.gl|goo\.gl\/maps)\//;
const GOOGLE_HOST = /(^|\.)google\.[a-z.]+$/;

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });

  try {
    const { url } = await req.json();
    let current = String(url || '').trim();
    if (!SHORT_LINK.test(current)) return json({ error: 'Podporované jsou jen zkrácené odkazy z Google Map' }, 400);

    for (let i = 0; i < 6; i++) {
      const res = await fetch(current, { redirect: 'manual', headers: { 'User-Agent': 'Mozilla/5.0' } });
      const location = res.headers.get('location');
      if (!location) break;
      current = new URL(location, current).toString();

      const next = new URL(current);
      // EU souhlas s cookies: skutečná adresa je v parametru „continue“
      if (next.hostname === 'consent.google.com' && next.searchParams.get('continue')) {
        current = next.searchParams.get('continue')!;
        break;
      }
      if (!SHORT_LINK.test(current) && !GOOGLE_HOST.test(next.hostname)) {
        return json({ error: 'Odkaz nevede na Google Mapy' }, 400);
      }
      if (/\/maps/.test(next.pathname) && GOOGLE_HOST.test(next.hostname)) break;
    }

    return json({ url: current });
  } catch (err) {
    return json({ error: String((err as Error)?.message || err) }, 400);
  }
});
