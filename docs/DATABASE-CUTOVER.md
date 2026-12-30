# BloodNet+ external database cutover preparation

Prepared on 2026-12-30. This is preparation, not permission to deploy.

## Decision and safety boundary

The owner-selected target is the existing external Supabase project
`blood-connect-ug`, ref `ebrpyqgvfnkgsfhtthso`, at
`https://ebrpyqgvfnkgsfhtthso.supabase.co`.

Keep the current Lovable project and its Cloud database intact as the legacy
deployment. Do not remove Cloud, change production rows, create test users,
copy personal records, run migration/seed commands, or publish during preparation.
Existing legacy accounts and sessions are not accounts or sessions in the new
project; no account transfer is planned.

## Supported setup, verified this turn

- The session's database tools still target Lovable Cloud, not the external project.
- The connector catalog says external Supabase connection is unavailable to a
  project that already has Cloud attached.
- Official documentation exposes **Settings → General → External Supabase →
  Connect** only for a project with no backend attached. This is not a supported
  in-place cutover while retaining Cloud.
- `SUPABASE_` names are reserved in Lovable Secrets. Do not attempt to override
  Cloud-managed values, edit generated integration files, or use alternative
  secret names to silently route this legacy app to another database.
- The connector list available in this conversation is empty. No authenticated
  external-project schema or auth-setting inspection was possible.

Sources:
- https://docs.lovable.dev/integrations/supabase
- https://docs.lovable.dev/features/secrets
- https://docs.lovable.dev/tips-tricks/external-deployment-hosting

## Precise owner action: choose a separate deployment target

### A. Separate Lovable project connected to the existing external project

1. Leave this project and its Cloud connection untouched.
2. On the Lovable dashboard, open **+ → Databases** in the prompt box, select the
   existing `blood-connect-ug` Supabase project, and create the separate project.
   If the organization is missing, a workspace owner/admin must link it first.
   Alternatively, in a separate project with no backend, use **Settings → General
   → External Supabase → Connect**, authorize the Supabase organization, then
   select **Connect** beside `blood-connect-ug`.
3. Explicitly require reuse of the existing BloodNet+ main source and existing
   schema; no sample data, DDL, automatic migration replay, or account migration.
   Do not publish a newly generated substitute app. Source transfer and the
   separate project's generated integration must be reviewed before deployment.
4. Use the supported Supabase connection to provide generated public config and
   server credentials. Do not paste keys in chat or manually override reserved
   variables under Secrets. Confirm browser and server target identity after
   connection; do not assume the connection alone proves all wiring is correct.
5. Complete the read-only external preflight and registration release gates below.
6. Request approval for that project's first publication and any domain change.

### B. Separate external host running this repository

1. Select a host that runs TanStack Start SSR and server functions, not static
   assets alone. Connect the existing repository without enabling automatic
   deployment of this preparation commit; no deployment has been approved.
2. Keep the current Lovable project unchanged. Set all five values below in the
   separate host's protected build/runtime environment. Do not commit a populated
   `.env` or put credentials in source, scripts, logs, or build artifacts.
3. This repository's existing clients already read these names. Its Vite/Nitro
   configuration supports external target detection; choose and validate the
   host/preset before making host-specific configuration changes.
4. Run `bun install --frozen-lockfile`, `bun test src/lib/registration.test.js`,
   and `bun run build` with the chosen target's configuration. Do not run
   `supabase db push`, database reset, Drizzle migrate/push, or seeds.
5. Verify the generated server output and browser bundle before any approved
   deployment. The browser must contain the external URL and publishable key only;
   the service-role key must be absent from browser assets and source maps.
6. Complete the external preflight and registration gates, then request explicit
   deployment approval. Do not redirect the legacy site's traffic yet.

## Environment contract

These are **five**, not four, environment variables. No credential values are
included in this document.

| Name | Location on a separate external host | Required value |
| --- | --- | --- |
| `VITE_SUPABASE_URL` | Build-time public configuration | External project URL above |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Build-time public configuration | External project's publishable key |
| `SUPABASE_URL` | Server runtime configuration | Same external URL |
| `SUPABASE_PUBLISHABLE_KEY` | Server runtime configuration | Same external publishable key |
| `SUPABASE_SERVICE_ROLE_KEY` | Server-only runtime secret | External project's valid service-role/secret credential |

Never prefix a privileged credential with `VITE_`. A publishable key is inherently
visible to browsers; it is not a private credential, and RLS remains essential.
Changing public variables requires rebuilding; changing a runtime secret requires
the host's supported rollout. Neither action has been performed.

There is no supported five-variable override procedure in this Cloud-connected
project's Lovable UI. For a separately connected Lovable project, the integration
manages its Supabase configuration/credentials. Other app secrets belong in
**Project Settings → Secrets**; reserved Supabase names do not.

## Source inspection and external verification status

- Main began this request at `31806d1`, containing registration safeguards.
- Browser operations use `src/integrations/supabase/client.ts`, which reads the
  two `VITE_` variables with SSR fallbacks to the corresponding server variables.
- `src/start.ts` attaches the session bearer token to server-function calls.
- `requireSupabaseAuth` validates claims using the server URL/publishable key.
- `provisionAccount` verifies the caller before dynamically importing the
  server-only admin client. The admin client reads the server URL/service-role
  credential; public registration cannot select the admin role.
- No runtime or generated integration changes are needed merely to prepare a
  separate target with this environment contract. No runtime files were edited.
- The repository contains all 13 intended SQL migration files. The five app-read
  RPCs and security triggers are defined there; this is source evidence, not proof
  of the external project's runtime state.
- ACTIVE_HEALTHY, 13 applied migrations, 16 RLS-enabled tables and zero records
  are owner-provided facts, not independently verified here. Do not use Cloud
  queries as evidence about the external project.

## Read-only external preflight

In the **external project's** Supabase SQL Editor, the owner can run
`docs/EXTERNAL-SUPABASE-PREFLIGHT.sql`. It contains only SELECTs of schema metadata
and aggregate counts, never personal rows. Share metadata/counts only, not keys,
tokens, connection strings, or personal records.

Verify:
- All 16 app tables, column types/defaults, seven enum types, constraints, and RLS.
- The migration ledger's versions match the 13 repository migration filenames.
- RPC signatures: `get_donor_directory()`, `get_emergency_feed()`,
  `get_emergency_private_details(uuid)`, `get_dashboard_stats()`,
  `get_my_appointments()`, `has_role(uuid, app_role)`, and
  `is_chat_participant(uuid, uuid)`.
- RPC search paths, security-definer flags and execution grants remain hardened.
  Do not grant anonymous execution to make signed-out pages work.
- Enabled status guards for hospitals, blood banks, profiles and donors; response
  identity and appointment update guards; timestamp triggers.
- Table/column grants and RLS policies match the final hardened migrations, not
  just the initial schema. Service-role provisioning must retain needed grants.
- Auth-user triggers do not conflict with explicit application provisioning.
- Existing Realtime publication membership supports notification/message
  subscriptions. Inspect only; do not change it during preparation.

In the external project's **Authentication** settings, inspect email/password
signup, confirmation requirements, Site URL, allowed redirect URLs (including
`/dashboard` and `/reset-password` on the selected deployment origin), and email
delivery configuration. Do not disable confirmation or enable anonymous/public
admin signup to bypass a problem. The selected deployment origin is still pending.

## Registration release gates still open

The current source skips `provisionAccount` when signup returns no session and
does not resume provisioning after confirmation/sign-in. With confirmation
enabled, the external deployment must not launch until a secure resumable account
completion path is implemented and tested. The signup request currently stores
only `full_name` as auth metadata; it does not retain the entire provisioning form.
Do not treat untrusted metadata as authority to grant roles.

Provisioning also performs separate profile, role, and donor/facility writes, not
an atomic transaction. An intermediate failure can leave an incomplete account;
the existing safeguard rejects that state but does not repair it. Decide and test
safe recovery before declaring registration ready. No schema changes or production
repairs have been made for these release gates.

## Approval boundary

Preparation is ready for owner review, not a completed cutover. The owner must
select/create the separate deployment target and authorize access to its external
project metadata. Resolve registration gates and verify that target without
production test accounts. Then explain and obtain approval for deployment,
traffic/domain changes, and any separately justified DDL. Cloud legacy data stays
untouched throughout.