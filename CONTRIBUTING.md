# Contributing

Use Node.js 26.15.1 or newer and Bun 1.5.0. Install with `bun install --frozen-lockfile --ignore-scripts`; keep bun.lock in every dependency change. TypeScript 7.1 checks components directly with svelte-check and @sveltejs/ts-content-mapper. See [Dependency review](docs/DEPENDENCIES.md).

Copy the environment and secret examples as described in the README. Use a dedicated development/test database, never a production database. The integration tests create polls, expire test records, and terminate TerminCount's realtime database connections to exercise recovery.

Before submitting a change, run `bun run test`, `bun run build`, and `bun run test:e2e`. The browser tests require PostgreSQL, Chromium/WebKit (`bun run playwright install chromium webkit`), and free ports 4173, 4174 and 4176. They intentionally run with a one-connection pool, two ordinary app processes and a third HTTPS-origin proxy fixture. Set DATABASE_URL when using a non-default local database. The responsive-layout check also runs on WebKit with an iPhone profile. Preserve idempotency-key behavior and test slow hydration/retry recovery when changing the input or mutation flows.

Keep all five language dictionaries consistent, preserve keyboard and read-only workflows, and check mobile layouts. Describe the behavior changed and the checks performed in the pull request.

Release instructions are in [Maintainers](docs/MAINTAINERS.md); deployment and restore procedures are in [Operations](docs/OPERATIONS.md).
