// Recibe los avisos de pago de Bold y los pasa a la base, que verifica la firma con la llave secreta.
Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("ok");
  const b = new Uint8Array(await req.arrayBuffer());
  if (!b.length || b.length > 100000) return new Response("vacío", { status: 400 });
  let s = "";
  for (let i = 0; i < b.length; i += 8192) s += String.fromCharCode(...b.subarray(i, i + 8192));
  const k = Deno.env.get("SUPABASE_ANON_KEY")!;
  const r = await fetch(Deno.env.get("SUPABASE_URL") + "/rest/v1/rpc/tienda_api", {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: k, Authorization: "Bearer " + k },
    body: JSON.stringify({ p_accion: "aviso_bold", p: { cuerpo: btoa(s), firma: req.headers.get("x-bold-signature") ?? "" } }),
  });
  if (!r.ok) return new Response("error", { status: 500 });
  const j = await r.json();
  return new Response(j.ok ? "ok" : "firma no válida", { status: j.ok ? 200 : 401 });
});
