# Dependency and Service Review

## 2.0.0: PostgreSQL and build-chain migration

PostgreSQL 19.0 is a new database major. The release uses the official Debian Trixie base (pinned index), with distro updates and an explicit refusal to initialize over PG18. The Wolfi rebuild, Go helper and Syft build stages are retired. Dependabot #44 proposed a 19.0 engine under the old 18.7 contract, which is why that change was not merged directly.

Bun 1.4.5 installs the frozen graph with scripts disabled; Node 26.14.0 builds and runs the server. The retired npm/node-gyp dependency path introduced the seven tar alerts. Direct packages follow stable releases checked on 2026-12-03. TypeScript 7.0.2 is active; svelte-check 4.7.9 still declares the 5/6 JavaScript API peer, so 6.0.3 is intentionally retained for that interface. The following sections are historical snapshots.

Dependency review for 1.6.2 on 2026-11-16. This covers TerminCount's source, build tools, app image and PostgreSQL service, not the host OS or Docker installation. Version freshness and known vulnerabilities are separate checks; no scan proves absence of unknown vulnerabilities. Old exact-version images remain unchanged. See the changelog for release changes; source integration does not update a running installation.

## Versions

After the 1.6.2 release, source builds use Syft 1.57.2, Wolfi snapshot
`9cc08528`, and minimatch 11.0.9 in the npm repair bundle. The table below
records the published 1.6.2 images, which are unchanged.

| Surface | Reviewed version | Notes |
| --- | --- | --- |
| Node | 26.13.1 Lithium LTS | Latest stable release, including the November HTTP/TLS/runtime security fixes; Node 27 remains alpha. |
| App/build Alpine | 3.24.4 / 3.24 repositories | Current stable branch; verified inside the reviewed build image, with available APK updates applied. |
| npm | 12.2.2 | Latest npm, with reviewed bundled-library repairs and CLI compatibility tests below. |
| Svelte / SvelteKit | 5.57.3 / 3.2.0 | Latest stable releases. |
| adapter-node / Vite plugin | 6.0.2 / 7.3.1 | Runtime ORIGIN preserved by tools/server.mjs; scoped merge replacement. |
| Vite / svelte-check | 8.3.8 / 4.7.8 | Type checking uses the native TypeScript 7 integration. |
| TypeScript | 7.0.2 compiler + 6.0.3 API bridge | Official alias pattern; no forced peer overrides. |
| Node types / Playwright | 26.6.6 / 1.65.1 | Latest releases. |
| pg / Bootstrap CSS / qrcode | 8.23.1 / 5.3.9 / 1.5.4 | Latest releases; no Bootstrap JavaScript or jQuery. |
| PostgreSQL | 18.7 | Latest stable engine/security release; PostgreSQL 19 RC is not stable. |
| PostgreSQL base | Wolfi snapshot de6300d8 | New digest supersedes PR #29's older snapshot; retain engine/libc/collation checks. |
| PostgreSQL startup helper | gosu 1.19 / Go 1.27.4 | Verified upstream source with locked user 0.5.0 / x/sys 0.50.0 repairs. |
| Helper SBOM generator | Syft 1.57.1 | Build-only; regenerates the inventory from the rebuilt executable. |
| Transitive build tools | Rolldown 1.2.19 / PostCSS 8.5.33 | Refreshed within declared parent ranges, including matching native bindings/types. |
| setup-node / npm ip-address / Undici repairs | 7.1.0 / 10.7.6 / 8.12.4 | SHA-pinned CI action; reviewed build-toolchain repairs. |
| Build-configuration merge | @stackline/deepmerge 1.1.2 | Exact scoped npm alias; vulnerable upstream deepmerge is removed. |
| npm pattern libraries | glob 14.0.6 / minimatch 11.0.8 | Explicitly reviewed npm 12.2.2 adaptation, not an upstream-compatible range update. |

Verify current releases again when publishing, using the npm registry and official [Node](https://nodejs.org/en/about/previous-releases), [Alpine](https://www.alpinelinux.org/releases/) and [PostgreSQL](https://www.postgresql.org/docs/release/) release information. Pinned releases are reviewed and reproducible, not permanently up to date. Dependabot watches application/build dependencies, actions and both Dockerfiles.

GitHub Dependabot vulnerability alerts and automated security-update pull requests were enabled and verified on 2026-10-16. These are separate from the weekly version-update schedule in dependabot.yaml. New pull requests still require review and passing checks; enabling security updates does not automatically merge or deploy them.

`npm outdated --all` also lists optional packages for other platforms, different release channels and versions outside upstream libraries' declared ranges. These are not all actionable upgrades. Do not force newer incompatible majors into another package's internals or downgrade prerelease-channel packages just to clear that report. Refresh compatible lockfile ranges, update the owning package when available, and record the remaining contract (notably the required TypeScript 6 API bridge).

## TypeScript and npm Compatibility

The [official svelte-check integration](https://github.com/sveltejs/language-tools/blob/master/packages/svelte-check/README.md) installs TypeScript 7 as `@typescript/native` and uses `--tsgo`. TypeScript 6 remains for upstream tools using the JavaScript compiler API that TypeScript 7 removed. It is not the active type checker. The bridge's major is excluded from automatic Dependabot upgrades until those consumers migrate; the active compiler alias remains monitored. Deleting this bridge or using force/legacy-peer-deps would break supported tooling. The checker was verified with an intentional type error, not just a passing run. Generated checker cache is reset to avoid stale virtual files after a component is deleted/renamed.

npm 12 bundles node-gyp 13.0.0, whose Undici range is version 6. Our locked build repairs first update node-gyp to 13.1.0, within npm's accepted range; that parent supports Undici 8, so Undici 8.12.3 is then installed without overriding a conflicting parent requirement. A real native addon test downloads/checks Node headers, compiles and loads the addon. The other compatible bundled repairs remain locked/audited. See [npm bundle](../tools/npm-bundle/README.md).

## 1.6.2 Security Repairs

The upstream [deepmerge advisory](https://github.com/advisories/GHSA-gcqx-w48m-w2h4) still lists no patched release. The Svelte plugin is the only consumer in TerminCount. A scoped npm override replaces its deepmerge dependency with the pinned [@stackline/deepmerge 1.1.2](https://github.com/alexandroit/stackline-deepmerge) implementation, not a relabeled vulnerable copy. Its source blocks `__proto__` in both target/source loops. The lockfile records the real package identity, integrity and provenance. Regression tests resolve through the actual plugin and cover nested null/primitive placeholders, null-prototype targets, malicious target/source keys, functions, symbols, arrays and configuration replacement semantics. Review this third-party replacement like any other dependency and retire the override once the owning plugin has a supported fix.

npm 12.2.2 still declares glob 13/minimatch 10. Their newest releases in those majors are still affected by [GHSA-3g3m-2fjr-6pw4](https://github.com/advisories/GHSA-3g3m-2fjr-6pw4) and [GHSA-g3hv-75wg-m249](https://github.com/advisories/GHSA-g3hv-75wg-m249). This release deliberately adapts the installed CLI to glob 14.0.6/minimatch 11.0.8 rather than claiming that a same-major update fixes them. The helper permits only those exact from/to versions on npm 12.2.2; all other unreviewed major replacements remain rejected. Installed-module API, cancellation, workspace/ci/tree/pack tests and native-addon builds run in Docker/CI. These libraries are build-only. The separate repair lockfile is audited; npm's original bundle metadata is not rewritten to disguise its older upstream ranges.

The Node [26.13.1 security release](https://nodejs.org/en/blog/release/v26.13.1) repairs embedded runtime issues that npm alerts cannot see. It embeds Undici 8.12.4, matching the managed application API implementation. Both app Docker stages use this Node release and apply the available stable Alpine package updates. The database uses the [PostgreSQL 18.7 security release](https://www.postgresql.org/docs/release/18.7/). A supported 18.x minor upgrade does not itself require dump/restore; custom indexes/extensions and collation changes still need assessment. See Operations before replacing a deployed container.

All-severity project, production-only and repair-bundle audits are release gates. Scan actual final app/database images on both architectures and the repaired build image separately. Container/CI verification and actual server acceptance are different gates; never mark an alert dismissed merely to produce a clean page. The older reviews below are retained as dated history and are superseded by the explicitly described 1.6.2 repairs.

### Remaining Vendor Findings on 2026-11-16

The rebuilt application and database final images have zero Scout findings on amd64 and arm64. This does not clear the build base: its actual-file scan retains five OpenSSL advisories (CVE-2026-107496, CVE-2026-88822, CVE-2026-88823, CVE-2026-95691 and CVE-2026-95692) in Alpine's OpenSSL 3.5.9-r0, plus the previously investigated musl revision mismatch. No glob/minimatch advisory remains in the repaired npm filesystem. Raw findings are retained without filtering, VEX or dismissals.

The official Alpine 3.24 [OpenSSL recipe](https://github.com/alpinelinux/aports/blob/3.24-stable/main/openssl/APKBUILD) still publishes 3.5.9-r0. Its [edge recipe](https://github.com/alpinelinux/aports/blob/master/main/openssl/APKBUILD) has the five backport patches in r1, but mixing edge binaries into a stable builder is not an assessed compatibility fix. Follow the [OpenSSL advisories](https://www.openssl-library.org/news/vulnerabilities/) and adopt a stable vendor backport when available. Build only trusted source, without production credentials; these APK libraries are not copied into the final application runtime. The musl CVE-2026-107891 fix is explicitly recorded at 1.2.6-r3 by the [Alpine 3.24 security database](https://secdb.alpinelinux.org/v3.24/main.json), despite Scout requesting edge's r6. Keep these two assessments distinct.

The actual Node 26.13.1 binary reports embedded OpenSSL 3.5.9. A clean npm/final-image scan does not prove that embedded cryptographic code is free of every upstream advisory. Keep tracking Node's vendor updates and assess the exposed API, rather than treating the Node version as a blanket OpenSSL fix. TerminCount serves HTTP behind the TLS proxy and does not expose CMS encryption or a general cryptographic-processing API; this limits the current reviewed surface, not the upstream library defect. No claim of a vulnerability-free entire toolchain or deployment is made.

Local verification passed seven unit/security tests and 30 browser/API tests, including mobile hydration, nine-option insertion, owners/read-only viewers, live updates, retries, cleanup and proxy origins. The database fixture restored and replaced the deployed 1.6.0 Wolfi image with unchanged synthetic records, sequences and collation versions. Both target architectures built successfully; the native-addon fixture and installed-CLI compatibility checks passed. Actual production acceptance remains separate.

## Historical Reviews

### Unpatched Build Dependency Reviewed on 2026-10-31

The full npm audit reports four low-severity affected dependency nodes, all tracing to one [deepmerge advisory, GHSA-gcqx-w48m-w2h4](https://github.com/advisories/GHSA-gcqx-w48m-w2h4). The latest deepmerge 4.3.1 is affected and the advisory lists no patched release. The chain is deepmerge -> Vite's Svelte plugin -> SvelteKit/adapter-node; it is not four independent vulnerabilities. npm's proposed force fix downgrades to obsolete pre-1.0 frameworks and is not a compatible security update.

Source inspection locates deepmerge in the plugin's build-configuration merge, not poll requests or vote processing. Our configuration is repository-controlled, the dev server binds loopback, and these packages are devDependencies. Production-only npm audit reports zero findings; final runtime scans and component inventory must still be verified independently. This narrows the reviewed exposure, not the upstream defect: keep the finding visible, never build untrusted code with secrets, and update the owning plugin/library once a supported fix exists. No audit suppression, forced override or obsolete downgrade is added.

### Go Update Metadata

PR #24's generated diff removed both module requirements and all checksums rather than upgrading user. The repair directory had no Go imports because the real source is downloaded only inside Docker; module tidy therefore treated it as empty. A tools-tagged import anchor now keeps both upstream dependencies visible to module tools without vendoring gosu or entering the compiled helper. The build verifies non-mutating tidy against the anchor and extracted, checksum-verified upstream source. Smoke checks guard required locks/checksums, and the database fixture checks both modules in the unique regenerated SPDX inventory. The user module's Go 1.24 minimum is satisfied by Go 1.27.3; release notes for unrelated modules in moby/sys do not describe the helper's actual update.

The reviewed source selects [Node 26.13.0 LTS](https://nodejs.org/en/blog/release/v26.13.0). This stable metadata-only LTS transition does not change the vendor's code from 26.12.1. Node 27's alpha channel is not a stable production upgrade. These source changes require a separately published patch before any deployment.

### Bundled npm Findings Reviewed on 2026-11-01

The actual repaired npm 12.2.1 build image retains two newly reported findings: [glob CVE-2026-118773](https://github.com/isaacs/node-glob/security/advisories/GHSA-3g3m-2fjr-6pw4) in 13.0.6 and [minimatch CVE-2026-118764](https://github.com/advisories/GHSA-g3hv-75wg-m249) in 10.2.5. The available fixes start in glob 14.0.2 and minimatch 11.0.1; latest stable releases are 14.0.3 and 11.0.3. npm 12.2.1 still declares glob ^13.0.6 and minimatch ^10.2.5, and its current dependants also declare the older majors. No compatible official npm update/backport was available at review time. The repair helper deliberately rejects such unreviewed major replacements. A forced swap, false component version or scanner exception is not a validated fix.

These findings concern filesystem-pattern work in the build/package-manager process, not the installed production application. Build untrusted contributions without credentials and with bounded job resources/timeouts. A future npm update, an independently tested compatibility adaptation or a separately reviewed package-manager migration is still needed to remove them. Keep this pending upstream work visible rather than claiming the whole toolchain is vulnerability-free.

The separate build-base Scout report also retains the previously documented Alpine musl stable/edge revision mismatch. Actual-file scans of both final images on 2026-11-01 returned zero findings on amd64 and arm64. The full npm project audit retains the four low-severity dependency nodes from the single unpatched deepmerge issue above; production-only and repair-bundle audits remain clear. The private npm installation's lockfile audit describes npm's original bundled dependency graph, not the replacements copied into its filesystem; use the actual-file scan and verified installed versions for that repaired toolchain. No raw findings are suppressed or removed.

Verification of the reviewed source passed type/smoke/HTTP API checks, the production build and all 29 browser/API tests after a verified database restore and replacement of the published 1.6.1 Wolfi container, with unchanged fixture data and collation versions. These are local/CI source-build results; no new images or version tags were published and no production deployment was performed in this review.

### Embedded Node HTTP Library

Published 1.6.0 uses Node 26.12.0 with embedded Undici 8.11.2 and application-installed Undici 8.12.2. Version 1.6.1 uses the [Node 26.12.1 security release](https://nodejs.org/en/blog/release/v26.12.1), which fixes the upstream TLS, DNS, HTTP, compression and permission issues and embeds Undici 8.12.2. This vendor update repairs the earlier embedded-Undici issues; deploy the new image to apply it. GitHub npm alerts and a zero-result package scan do not substitute for the runtime vendor's advisories.

TerminCount now locks Undici 8.12.3, whose additional fixes preserve queued-request async context and replace HTTP/2 connections stalled after stream timeouts. Its [official install() API](https://github.com/nodejs/undici/tree/v8.12.3#global-installation) runs before loading the server, dev/build tools or container health check. This replaces fetch and its matching body/header, WebSocket and EventSource APIs together. Tests verify the installed identities and lowercase/uppercase integrity validation. This remains an application API installation, not an alteration of the vendor binary. Recheck embedded versions and advisories on subsequent vendor releases.

## Container Findings

### 1.6.1 Maintenance Reviewed on 2026-10-23

The combined review covers Dependabot #17-20 plus Node 26.12.1, npm 12.2.1, Go 1.27.3 and Vite 8.3.5. Fresh app and database builds with SBOM/provenance reported zero Scout findings on both amd64 and arm64. The helper inventory describes the rebuilt binary, not the vendor's older x/sys dependency; no advisories were suppressed. The full browser/API fixture passed after replacing a published 1.6.0 Wolfi cluster with unchanged data and database/actual collation versions. These are local source-build results, not evidence of a new image publication or production deployment.

The separate Alpine build-base scan reports one finding, CVE-2026-107891, for musl 1.2.6-r3 using a `<1.2.6-r6` threshold. Alpine's [3.24 security database](https://secdb.alpinelinux.org/v3.24/main.json) lists this CVE as fixed in 1.2.6-r3. Its [stable APKBUILD](https://gitlab.alpinelinux.org/alpine/aports/-/blob/3.24-stable/main/musl/APKBUILD) includes the patch with SHA-512 `df73a35b9da531021ad5b1a6aad12b9d8d69de2bed7fc91b1156d9727476ab25c0d3c2341d60488152ee8ccbddb83786e91fff950cdb177b9b04673da98fdc4e`; [edge](https://gitlab.alpinelinux.org/alpine/aports/-/blob/master/main/musl/APKBUILD) ships that identical patch as r6. The installed stable package is r3, built on 2026-10-21. This is evidence of a branch-revision mismatch in the scanner, not a reason to mix edge packages into the stable image. The raw finding remains visible, without exceptions/VEX filters. Both app build/runtime stages enforce `musl>=1.2.6-r3` through APK's native version constraint; a zero-result scratch scan alone would not establish that the copied libc is patched. Recheck this scoped assessment on subsequent package/advisory updates.

### Published Alpine Database Images

The published 1.5.1 database image uses Alpine 3.24 and libxml2 2.13.9-r2. Rebuilding that image on 2026-10-16 retained 11 findings: one high, five medium and five low. Neither another PostgreSQL 18.6 tag nor Debian stable repairs those library findings; the engine is already current. PostgreSQL 19 RC1 is not an appropriate production security fix for an operating-system library. No findings were suppressed.

### Wolfi Database Migration in 1.6.0

The database source uses the [Chainguard PostgreSQL image](https://images.chainguard.dev/directory/image/postgres/overview), pinned by its multiarch digest, with the same PostgreSQL 18.6 engine and libxml2 2.15.4-r1. It preserves UID 70, native Docker Secrets, the PostgreSQL entrypoint and the deployment's data path. Unlike a library copied over an incompatible ABI, this PostgreSQL package is built against the newer XML library. The source archive of gosu 1.19 is checksum verified and now rebuilt with Go 1.27.3 and locked user/x/sys dependencies. The full refreshed filesystem is copied into a scratch final stage, so an older helper binary is not retained in distributed layers.

The 2026-10-23 base changes the vendor helper inventory from gosu 1.19-r19 to r20. The build now replaces the actual unique vendor filename instead of adding a file with the obsolete revision. CI verifies that exactly one inventory exists and describes the locked x/sys version. This repairs stale inventory rather than suppressing a vulnerability.

Local final-image scans on 2026-10-16 found zero vulnerabilities in both amd64 and arm64 Wolfi builds. Syft regenerates the helper's SPDX inventory from the rebuilt executable rather than keeping the base's obsolete x/sys 0.1.0 inventory. No advisory is ignored or suppressed. The older 1.5.1 images remain unchanged; these scan results do not establish that a running server has been migrated.

This changes musl to glibc and therefore requires a verified logical dump/restore into a fresh data directory, not an in-place image swap. The startup guard refuses unmarked legacy clusters without changing their contents. A new cluster creates a per-cluster `wolfi-glibc-v1` marker beside PGDATA; retain this marker in physical backups. It is migration metadata, not a backup. Never manufacture the marker on an old cluster to bypass the check. See [Operations](OPERATIONS.md#wolfi-database-migration).

CI tests Secret-file initialization, rejection of a legacy cluster, unchanged legacy data, full dump/restore, UTF-8 values, owner-like hashes, JSON vote data, expiry timestamps, identity sequences, XML queries, restart persistence and all browser/API tests against the restored database. Production migration and image publication remain separate gates. Rebuild and scan both final architectures before publishing; a new base is not a permanent vulnerability-free guarantee.

The database retains root startup for directory initialization, then runs PostgreSQL as UID 70 with the existing reduced capabilities/read-only Compose contract. A policy requiring a non-root image USER may still flag initialization; do not mislabel that result compliant. App image and npm build-base scans are separate, and their zero results do not invalidate the embedded Node advisories discussed above.

## Source Review and Verification

The review included poll/session authorization, Origin handling, input limits and parameterized SQL, transactions, realtime subscriptions/recovery, cleanup, browser mutation flow, route changes, sharing, layout, themes, server startup and deployment/release documentation. It found and reproduced duplicate retries, writes expiring while blocked, stale tally/subscription state after SPA navigation and options lost when typed before hydration completed. Regression tests now cover their repairs, lost-response/reload recovery and receipt cleanup.

Expired cleanup now runs in bounded background transactions with SKIP LOCKED; it no longer performs one unbounded startup delete. Vote/undo row-lock waits and statements are time limited. PostgreSQL remains the shared source of truth, with atomic receipts/votes/notifications. The current SvelteKit/PostgreSQL stack supports these contracts without another framework migration.

Browser tests cover desktop/mobile layout, ownership, XSS escaping, public live updates, single-connection pool concurrency, HTTP/HTTPS proxy origins, listener/EventSource recovery, sharing, keyboard/theme accessibility and initial rendering without JavaScript. Container checks cover Secrets, read-only startup, existing PostgreSQL data, dump/restore, native build tools and both supported architectures. Deployment on the actual server is a separate gate; local fixture results do not confirm production has been updated.
