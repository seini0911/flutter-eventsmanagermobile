// Container healthcheck: the web server is up (it does not check the API).
export function GET() {
  return new Response("ok", { headers: { "Cache-Control": "no-store" } });
}
