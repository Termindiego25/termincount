# Security Policy

Since 2.0.0 the builder no longer installs packages with npm or uses node-gyp. Bun installs from bun.lock with lifecycle scripts disabled. The final app image contains Node, not Bun or npm. This removes the project dependency behind Dependabot alerts #2 through #11; it does not certify every upstream binary or historical image. The Svelte plugin no longer depends on deepmerge; the historical override is no longer needed.

The database build uses Debian setpriv rather than the Go-based privilege dropper from the upstream image. Debian findings are tracked separately from JavaScript advisories. In particular, [CVE-2026-102010](https://security-tracker.debian.org/tracker/CVE-2026-102010) is still listed against gcc-14 in Trixie; do not mix unstable distribution packages or suppress findings to obtain a clean scan.

Security fixes are provided for the current 2.0 release series. Version 1.6.2 selects Node 26.13.1 Lithium LTS and PostgreSQL 18.7, both security updates. Install both current images; changing the source or app container alone does not patch the database. Keep following vendor security patches. Existing 1.5 installations require the documented database migration when adopting 1.6.

Report vulnerabilities through the repository's private GitHub vulnerability reporting facility when enabled, or email diego@diegosr.es. Do not include credentials, owner cookies, database dumps, or private poll links in public issues.

TerminCount is a manual counter, not an authenticated election system. Anyone who knows a public result URL can read it. Only the browser with the owner session cookie can change votes; clearing that cookie loses ownership. There is currently no recovery or account system.

Run behind HTTPS, keep PostgreSQL private, protect secret files and backups, and apply request limits at the edge for an Internet-facing installation. Browser writes require the matching Origin header. Do not enable Cloudflare Rocket Loader or cache HTML, API, or SSE responses.

Dependency audits and container scans report known issues at the time of scanning; they are not a guarantee that the application is free of vulnerabilities.

The [deepmerge advisory GHSA-gcqx-w48m-w2h4](https://github.com/advisories/GHSA-gcqx-w48m-w2h4) still has no upstream deepmerge release fix. Version 1.6.2 removes that package from the Svelte plugin's dependency path using the explicitly pinned @stackline/deepmerge 1.1.2 compatible replacement. Regression tests resolve the actual plugin dependency and exercise poisoned target/source objects, nested placeholders and configuration semantics. The replacement is build-only and is monitored by Dependabot. The advisory is resolved by removing the vulnerable implementation, not by dismissing it or downgrading the framework.

Version 1.6.2 explicitly adapts npm 12.2.2's bundled glob/minimatch to the patched 14.0.6/11.0.8 APIs. This is a project-reviewed compatibility adaptation, not an upstream npm fix: its exact npm/from/to versions are guarded and installed-CLI/native-build regressions are required. Other unreviewed major swaps still fail closed. The actual repaired filesystem must be scanned; npm's original bundled lockfile does not describe the copied repairs. A clean final-image scan must not be presented as a clean build toolchain. See the [dependency review](docs/DEPENDENCIES.md).

The 2026-11-16 build-base scan still reports five OpenSSL findings in stable Alpine's 3.5.9-r0; the available r1 backports are in edge, not the selected stable branch. Node 26.13.1 also reports embedded OpenSSL 3.5.9, which needs vendor/API-specific review beyond npm alerts. These findings are not suppressed or declared fixed. See [Remaining vendor findings](docs/DEPENDENCIES.md#remaining-vendor-findings-on-2026-11-16) for exact advisories, actual final-image scan scope and the separate vendor-confirmed musl backport mismatch. Keep following stable vendor fixes; do not replace stable libraries with unreviewed edge packages merely to clear a scanner.

The 2026-10-21 [Node 26.12.1 security release](https://nodejs.org/en/blog/release/v26.12.1) repairs issues affecting the Node 26.12.0 binary in TerminCount 1.6.0. TerminCount 1.6.1 selects 26.12.1; deploy the new app image to apply it. GitHub npm alerts alone do not cover embedded runtime libraries or establish that a running container is patched.

The 2026-10-23 build-base scan's musl CVE-2026-107891 finding is retained in the raw report. Alpine 3.24 records its backport as fixed in r3, while the scanner requires edge's r6; the matching vendor patch and package floor are documented in the [dependency review](docs/DEPENDENCIES.md#161-maintenance-reviewed-on-2026-10-23). Do not suppress unrelated findings or infer that an empty scratch-image scan validates its source libraries.

Scan the PostgreSQL image separately from the TerminCount image. Official database images can include flagged operating-system libraries and startup helpers even when PostgreSQL itself is current. Review the affected component and reachable code paths, apply upstream updates when available, and retain network isolation. A clean application-image scan does not establish a clean deployment; do not suppress findings merely to obtain a passing badge.

The older 1.5.1 database image has unresolved libxml2 findings in Alpine 3.24. Version 1.6.0 uses the repaired XML library on Wolfi and requires logical dump/restore; do not replace the old database image against existing files. See [Dependency review](docs/DEPENDENCIES.md) and [Operations](docs/OPERATIONS.md#wolfi-database-migration). Do not expose the database port publicly or use it as an untrusted SQL/XML processing service. Network isolation reduces exposure; it does not remove a vulnerability.
