# OpenCAMA Roll Reviewer

Roll Reviewer is the [OpenCAMA](https://civillabs.app/opencama) app for checking assessment
model results across a jurisdiction, and working through the problems as a team before the
roll is final.

It's designed to run alongside [Civil OS](https://github.com/civil-labs/civil-os), or on its
own.

## Status

This is early development, and the review tools aren't built yet.

**Works now**

- signing in through an OpenID Connect (OIDC) identity provider
- a full-screen map, with a basemap you choose
- an admin page that checks access with [Open Policy Agent](https://www.openpolicyagent.org)
  (OPA), but has no admin tools yet

**Planned**

1. Draw an area on the map and open a ticket on it, to show where the results look wrong.
2. Review and comment on colleagues' tickets, and close your own once the issue is fixed.
3. Bring in model results, and use them to assign values to parcels.
4. Export the final assessment roll.

## Run it locally

You need [Docker](https://docs.docker.com/get-docker/) with Compose v2. The stack includes a
stand-in identity provider, so there are no accounts to set up.

1. Add this line to your hosts file, so your browser can reach the stand-in:

   ```text
   127.0.0.1 mock-oauth.local
   ```

2. Start everything:

   ```sh
   docker compose up --build --wait
   ```

3. Open <http://localhost:3000> in Chrome or Firefox, and sign in with any username.

The default basemap only shows country outlines, so zoom out to see it.

It uses ports 3000, 3001, 6379, 8080 and 8181. To move the app off 3000, set `FRONTEND_PORT`.
To stop it:

```sh
docker compose down
```

### Opening the admin page

The admin page denies everyone until OPA has a policy. This one lets in anyone with the
`Admin` role:

```sh
curl -X PUT --data-binary @- http://localhost:8181/v1/policies/rollreviewer <<'EOF'
package rollreviewer.authz

default allow := false

allow if "Admin" in input.user.roles
EOF
```

Then log out, and sign in with these optional claims:

```json
{"roles": ["Admin"]}
```

OPA keeps the policy in memory, so add it again after a restart.

## Settings

Settings are environment variables on the backend, checked at startup. A missing or wrong one
stops it, and the message names it.

| Setting | Default | What |
|---|---|---|
| `OC_RR_OIDC_ISSUER` | Required | The identity provider's issuer URL |
| `OC_RR_OIDC_CLIENT_ID` | `rollreviewer-client` | The app's client ID |
| `OC_RR_OIDC_CLIENT_SECRET` | `rollreviewer-secret` | The app's client secret. Always change it outside local use |
| `OC_RR_OIDC_REDIRECT_URI` | `http://localhost:3001/api/auth/callback` | The callback URL registered with the identity provider |
| `OC_RR_OIDC_SCOPES` | `openid profile email` | What to ask the identity provider for |
| `OC_RR_OIDC_AUTH_URL` | From the issuer | Where to send browsers to sign in, if it differs from the issuer |
| `OC_RR_OIDC_TOKEN_URL` | From the issuer | Where the backend gets tokens, if it differs from the issuer. **Always called over plain HTTP**, so use it only inside a private network |
| `OC_RR_VALKEY_URL` | `redis://localhost:6379` | [Valkey](https://valkey.io), which holds sessions |
| `OC_RR_OPA_URL` | `http://localhost:8181` | OPA, which decides who can do what |
| `OC_RR_BASEMAP_URL` | MapLibre's demo map | A MapLibre style. The backend fetches it **with the signed-in person's access token**, so use only a host you trust with that |
| `OC_RR_PORT` | `3001` | The backend's port |
| `OC_RR_LOG_LEVEL` | `debug` | `silly`, `trace`, `debug`, `info`, `warn`, `error` or `fatal` |
| `OC_RR_NODE_ENV` | `development` | Set to `production` outside local use |

Roles come from the ID token's `roles` claim, or `groups` if there isn't one.

## Develop

With [mise](https://mise.jdx.dev) installed:

```sh
mise install                    # Node and pnpm, as pinned in mise.toml
pnpm install --frozen-lockfile
```

| Script | What |
|---|---|
| `pnpm lint` | oxlint |
| `pnpm test` | Vitest |
| `pnpm build` | Type-checks and builds everything |

To see a change in the browser, run `docker compose up --build --wait` again. The frontend's
dev server doesn't pass `/api` to the backend yet, so it can't sign in or load the map by
itself.

### Layout

| Path | What |
|---|---|
| `apps/frontend` | The web app: React, TypeScript, TanStack Router and MapLibre. nginx serves it, and sends `/api` to `http://backend:3001` |
| `apps/backend` | Hono and tRPC on Node.js. It handles sign-in, and keeps tokens on the server |
| `packages/contracts` | Types and Zod schemas that both share |
| `agents` | Design notes, including [what the app is for](agents/APP.md) and [how sign-in works](agents/AUTHN.md) |
| `docs` | [Repository, release and image setup](docs/github-setup.md) |

Pull request titles must be [conventional commits](https://www.conventionalcommits.org). This
repository is public, so never add real jurisdiction data or name a customer in it.

## License

See [LICENSE](LICENSE).
