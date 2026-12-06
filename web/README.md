# JOSENT web (Next.js)

Guest pages, the web Studio, institution back-offices and JOSENT Control will live here.
R0 ships the foundations: design tokens, phone + OTP sign-in, the account page and a live platform status.

- **Security:** the browser never talks to the API and never sees a token. Server actions and
  server components call the API (`API_INTERNAL_URL`); tokens live in httpOnly cookies.
- **Speed on 2G/3G:** pages are prerendered shells with streamed dynamic parts (Cache Components);
  only the sign-in form ships JavaScript. Fonts are self-hosted by `next/font`.
- **API types** are generated from `../api/openapi.yaml`: `npm run gen:api` (CI fails if they are stale).

## Run
`docker compose up -d --build` from the repository root → http://localhost:13000
or `npm run dev` with the API running (`API_INTERNAL_URL=http://localhost:18080`).

## Checks (same as CI)
```bash
npm ci && npm run typecheck && npm run lint && npm run build
```
