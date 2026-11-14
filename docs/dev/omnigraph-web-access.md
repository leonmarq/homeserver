# Web access

ChatGPT and Claude web connect to `https://dyn.aiomvp.com/web/mcp` using OAuth.
Use the name **Agile Company Knowledge** and choose OAuth/sign-in. Leave the
optional client ID and secret fields empty: MCP client registration is automatic.
The GitHub OAuth app credentials belong only to the server. Approve the gateway
consent page, then sign in to GitHub as `leonmarq`.

In ChatGPT, add a custom MCP server under Plugins, install the resulting plugin,
and select it with `@` in a new conversation. In Claude, add a custom connector
under Customize → Connectors and enable it in the conversation. Product and
workspace access policies can limit these menus. Test by asking it to list the
projects in graph `knowledge`, then search one project.

The gateway supplies the three-source-root scope and knowledge workflow in its
MCP initialization instructions. Web clients can search imported evidence but
cannot inspect the workstation's current local files. Supply current evidence
when a decision depends on freshness. Confirm decisions and tasks before saving
source-linked updates on review branches.

## Implementation

The gateway uses FastMCP 4.2.0's GitHub OAuth provider and MCP proxy. It accepts
only the verified GitHub subject `80222338`, Leon's immutable account ID. Its
GitHub scope is `read:user`; it does not request repository access. MCP clients
use authorization code flow with PKCE, an explicit consent screen, and an
allowlist of ChatGPT/Claude redirect URLs. Registration supports DCR and CIMD.

OAuth credentials are encrypted in persistent file storage. The gateway's
private configuration and signing/encryption keys live at
`/home/leon/.local/share/agile-company-knowledge/secrets/gateway.json` (0600).
Encrypted OAuth state lives in the sibling `oauth-state/` directory (0700).
Those files are outside both Git repositories and the graph backup archive.
Preserve them separately for seamless recovery; replacing them requires clients
to reconnect. Access tokens last one hour; fallback refresh lifetime is 30 days.

The gateway connects to Omnigraph with the existing restricted `act-agent`
credential. Incoming headers, including GitHub/client credentials, are not
forwarded to Omnigraph. Applied graph policy permits reads and review-branch
proposals, and denies main writes and merges. The gateway adds no administrator
authority. No graph schema or records change during installation.

The original `/mcp` endpoint and CLI targets retain static-token authentication.
OAuth discovery and login routes go to the gateway; `/web/mcp` is its protected
MCP endpoint. Both endpoints serve the same graph. Omnigraph supports native
OIDC resource identities, but requires an external issuer and short-lived
admission publications. This deployment uses a maintained OAuth gateway to
reuse GitHub sign-in without adding an OIDC identity service and publisher.

## Operations

On the server, compose the base configuration with the OAuth overlay:

```sh
docker compose -f /opt/homeserver/omnigraph/compose.yaml -f /opt/homeserver/omnigraph/compose.oauth.yaml up -d oauth-gateway
```

The Dockerfile and application are under `deploy/oauth-gateway/` in the
authoring repository and `omnigraph/oauth-gateway/` in the homeserver repository.
Traefik uses `deploy/traefik.oauth.yml`, installed as
`/opt/homeserver/traefik/dynamic/omnigraph-oauth.yml`. The gateway has no published
host port, runs as UID 1000, has a read-only root, and is limited to 512 MiB and
one CPU. Access logging is disabled to keep OAuth callback parameters out of
ordinary HTTP logs.

The GitHub OAuth application has homepage `https://dyn.aiomvp.com` and callback
`https://dyn.aiomvp.com/auth/callback`. These are distinct from the MCP client's
ChatGPT/Claude redirect URI. Rotate app credentials through private files and
restart the gateway. Preserve signing/encryption keys during routine restarts.

## Validation on 2026-11-14

Six authentication tests passed: anonymous denial, resource/PKCE discovery,
owner-only identity admission, invalid-token rejection, supported web client
registration and unrelated redirect rejection. An in-process test inside the
production container exercised the private Omnigraph upstream using a temporary
test identity: 24 tools listed, all 30 projects read, source search succeeded,
and agent merge was denied. No test identity or authentication bypass was
installed on the public service. Browser OAuth consent and the first query in
the user's ChatGPT account still require the user's sign-in.

Omnigraph 0.15.0 crashed on the first MCP tool call with a Tokio worker stack
overflow. Verified lock recovery preserved its stopped state, established no
remaining writer, and released the exact serving lock. The approved fixed build
passed an isolated-copy test before live deployment. The live graph remains at
the pre-installation commit. Backup `cluster-20261114T200155Z.tar.gz` restored
5,100 records with canonical SHA-256
`678346650894d2fc72785710a13129de259b87f77f021512177863aa88b720e4`.

To remove web access, remove the OAuth Traefik route and stop only the gateway.
The original Omnigraph endpoint and local clients continue working.

## References

- [Omnigraph MCP and OIDC](https://www.omnigraph.dev/docs/operations/mcp)
- [Omnigraph OIDC identity requirements](https://www.omnigraph.dev/docs/operations/server)
- [FastMCP GitHub provider](https://gofastmcp.com/docs/integrations/github)
- [FastMCP proxy](https://gofastmcp.com/docs/servers/providers/proxy)
- [ChatGPT OAuth contract](https://developers.openai.com/plugins/build/auth)
- [Claude custom connectors](https://support.claude.com/en/articles/11175166-get-started-with-custom-connectors-using-remote-mcp)
