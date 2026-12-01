# Shared Hetzner deployment

The playground runs at https://pay-rails.whoptools.com on the shared WhopTools server
(`5.222.54.11`, named apps), alongside the Webflow integration. Each app has its own container
and hostname behind Kamal Proxy. The playground stores its data and its job queue
in SQLite on a Docker volume. It started with a fresh sandbox database on
December 1, 2026, when it moved off its PostgreSQL 17 container; earlier records
were not imported. The former Neon project and Render service have been deleted.

## Layout

- Releases: `/opt/pay-whop/releases/<commit>`
- Active release: `/opt/pay-whop/current`
- Runtime environment: `/opt/pay-whop/shared/runtime.env` (root-owned, mode 0600)
- Container: `pay-whop-app`, private port 3001, external Docker network `kamal`
- App limits: 512 MB RAM and half a CPU; bounded Docker logs; automatic restart
- Data: SQLite at `examples/rails/storage/production.sqlite3` on volume `pay-whop_app_data`

Keep `SECRET_KEY_BASE` and the sandbox Whop settings stable, and leave `DATABASE_URL` unset. Never
commit runtime secrets or include them in the Docker build context. The app
refuses to boot with a live Whop environment.

## Database

The app and its Solid Queue jobs share one SQLite database in the
`pay-whop_app_data` volume, mounted at `/app/examples/rails/storage`. Solid Queue
runs inside Puma, with the five-minute delivery recovery as a recurring task. The
start command creates or migrates the database on boot. It refuses to start while
`DATABASE_URL` is set, because Rails would use that URL instead of SQLite.
Never delete `pay-whop_app_data` during an application deployment.

This sandbox demo has no scheduled or deployment-time database backups, by
owner decision on November 17, 2026. Persistent storage still survives
application deployments.

Moving to a fresh database also rotated `SECRET_KEY_BASE`, invalidating old
browser sessions and signed customer references before numeric IDs could be
reused. Keep the new secret stable for subsequent deployments. The sandbox
seller mapping was carried over; old users, payments and subscriptions were not
imported. Whop's own sandbox records remain at Whop.

## Automatic deployments

Pushes to `main` run the complete CI matrix. Only a successful matrix starts the
Hetzner deployment job. Pull requests never receive the deployment key. Deploys
are serialized, and a superseded commit is skipped before build and activation.

GitHub secrets `HETZNER_DEPLOY_KEY` and `HETZNER_KNOWN_HOSTS` hold a dedicated SSH
key and the pinned server host key. The Unix account `pay-whop-deploy` has a forced
SSH command and no forwarding or interactive shell access through that key.
Its only sudo command is `/usr/local/sbin/pay-whop-deploy`, installed from
`deploy/hetzner.sh`. That root-owned script accepts only `deploy <commit SHA>` and
fetches that exact revision from `whoptools/pay-whop` after checking it is current
`main`. Application credentials remain on the server.

The server builds with its dedicated resource-limited `pay-whop-builder`, stops
the builder, then replaces the app container. It checks container health and
HTTPS before advancing `current`. Activation failure restores the previous app
image. The shared proxy, Webflow app and database are not restarted. This is a
single-container deployment, so replacement can briefly interrupt requests.

Monitor the **Deploy to Hetzner** job in the repository's CI workflow. To retry a
failed deployment, rerun the failed GitHub Actions jobs. A newer main revision
will supersede an older retry. Keep releases and images needed for rollback.

## Operator access

For a manual deployment of the current, CI-verified main commit:

```sh
ssh root@5.222.54.11 "/usr/local/sbin/pay-whop-deploy 'deploy <40-character SHA>'"
```

Changes to the deployment script itself require an operator to install the
reviewed `deploy/hetzner.sh` at `/usr/local/sbin/pay-whop-deploy` (root-owned, mode
0755). The restricted CI account cannot replace that script or rotate its key.
The build context excludes private environment files, Git history and temporary
files. The app start command applies migrations and starts Puma with Solid Queue
running in the same process; it refuses to boot with a live Whop environment.

## Webhooks and rollback

The Whop webhook endpoint may use either `https://pay-rails.whoptools.com/pay/whop/webhooks`
or the legacy `https://pay.whoptools.com/pay/whop/webhooks`; both are served in place.
Preserve the existing endpoint's event list, dated API version, signing secret and
child-event setting when moving its URL.

## Hostnames

`pay-rails.whoptools.com` is canonical (`DEMO_HOST`). The previous hostname,
`pay.whoptools.com`, remains routed by Kamal Proxy and listed in `LEGACY_HOSTS`:
browser GET/HEAD requests receive a 301 to the canonical host, while webhook POSTs
and `/up` are served in place. Both hostnames are DNS-only Cloudflare A records.
The cutover on November 18, 2026 installed the two-host deploy script and set
`DEMO_HOST`, `LEGACY_HOSTS` and `WHOP_RETURN_URL` in the runtime environment.

The former Render service and Neon database are retired. Application rollback
uses previous Hetzner images with the current database; it does not restore
older data or reverse migrations. Demo records are disposable.
