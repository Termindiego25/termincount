# Maintainers

Release commands belong here rather than in the user-facing README.

A shipped fix is not complete at Git merge. Publish both multi-platform images for the same release commit, verify their exact and moving tags against the registry, and only then publish the GitHub release. Deploying to a running installation is a separate step.

1. Update package.json, bun.lock, the Docker VERSION default, Compose image defaults, and the changelog. Keep the package manager version consistent with Docker.
2. Run `bun install --frozen-lockfile --ignore-scripts`, `bun run test`, `bun run build`, `bun run test:e2e`, and `bun audit`. Scan the build stage, exported runtime and PostgreSQL separately. The runtime copies Node and its shared libraries into scratch; it still needs rebuilding when Node or Alpine publishes fixes.
3. Commit the reviewed files, create an annotated tag matching package.json (currently `v2.0.1`), and push the commit/tag to GitHub. Do not rebuild a release from an uncommitted working tree.
4. Create a docker-container builder once if needed:

   ```bash
   docker buildx create --name termincount-builder-node26 --driver docker-container --driver-opt image=moby/buildkit:v0.35.0
   docker buildx inspect termincount-builder-node26 --bootstrap
   ```

5. `node tools/release.mjs --check` validates all target architectures without publishing. `bun run release` exports an OCI archive under artifacts/ with SBOM and max provenance. `node tools/release.mjs --push` publishes the exact version, compatible minor-series tag, and latest tag. Publication requires the matching local release tag at HEAD and a clean tree.
6. Publish the matching database image with `node tools/release.mjs --database --push`. Its tags are derived from the pinned official PostgreSQL base version. Never repoint the old database-major tags.

The script derives version and full Git revision from the repository, records a UTC build date, attaches OCI index annotations, and always fetches base metadata with `--pull`. It refreshes base/runtime-base layers so APK security updates are not hidden by an unchanged Docker tag and layer cache. The default platforms are amd64 and arm64; Node 26 has no official ARM32 image. Override TERMINCOUNT_BUILDER or TERMINCOUNT_PLATFORMS only for a deliberately different supported builder/platform set. Release exports and metadata files are ignored by Git and excluded from Docker build context. Inspect the actual BuildKit version: pulling a new image does not upgrade a previously created builder container.

Authenticate Docker Hub using `docker login` before publication. Credentials should stay in Docker's credential store, not in this repository. Check the pushed manifest, attestations, and per-architecture CVEs afterwards. Review Docker Scout policy results separately: missing base-image policy data is not the same as a passing policy, and a clean CVE scan is not a complete security audit.

The reviewed runtime uses Node 26.15.0 LTS, Bun 1.4.5, SvelteKit 3 and adapter-node 6. TypeScript 7 is the active checker through the official alias/--tsgo integration, alongside the required TypeScript 6 API bridge. Do not remove the bridge until the upstream consumers migrate their APIs. Node major updates must also update CI, engine/type definitions, runtime libraries and platform support. Do not treat alpha releases as stable upgrades. CI tests the merge replacement, frozen install, build, database compatibility and browser/API contracts.

Never equate an up-to-date tag or a clean app scan with a clean stack. Review [Dependency review](DEPENDENCIES.md) and rescan after an upstream fix. Both Dockerfiles are watched by Dependabot. The official Debian PostgreSQL base is pinned by digest. Review engine and data compatibility independently of image scanner results.

CI migrates a disposable 1.6.3 Wolfi database by dump/restore, verifies the old cluster is refused unchanged, then checks XML, sequences, restart, and browser/API behavior on PostgreSQL 19.

After verification/publication, remove the containers, networks, local image tags and dedicated builders created for the review. Inspect exact names, labels, mounts and other consumers first; never use a global system/volume prune on a shared development host. Preserve real data, credentials, backups and compact release evidence. The database fixture cleans its disposable resources in a finally block; manually started tests need equivalent cleanup. Delete reproducible OCI exports, extracted image layers and obsolete temporary dependency trees after keeping the reports and publication digests.

On development hosts with exhausted default Docker address pools, select an unused, non-overlapping disposable IPv4 CIDR using TERMINCOUNT_TEST_SUBNET before invoking the database fixture. It affects only the labeled test network and is removed by the fixture; do not delete other projects' networks or alter production Compose for this test-host limitation.
