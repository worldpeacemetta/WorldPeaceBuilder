import { lookupUsdaBarcode, normalizeGtin } from "./lookup.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return Response.json(body, { status, headers: cors });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: cors });
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return json({ error: "Sign in required" }, 401);
  }

  const body = await request.json().catch(() => null);
  const barcode = body?.barcode;
  if (!normalizeGtin(barcode)) return json({ food: null });

  const apiKey = Deno.env.get("USDA_FDC_API_KEY");
  if (!apiKey) return json({ error: "USDA lookup unavailable" }, 503);

  try {
    const user = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
      headers: {
        Authorization: authorization,
        apikey: Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      },
      signal: AbortSignal.timeout(1000),
    });
    if (user.status === 401 || user.status === 403) {
      return json({ error: "Sign in required" }, 401);
    }
    if (!user.ok) return json({ error: "Authentication unavailable" }, 503);
    return json({ food: await lookupUsdaBarcode(barcode, apiKey) });
  } catch {
    return json({ error: "USDA lookup unavailable" }, 503);
  }
});
