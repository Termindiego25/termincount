import { readFile, mkdir } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(await readFile(path.join(root, 'package.json'), 'utf8'));
const allowed = new Set(['--push', '--check', '--database']);
const args = process.argv.slice(2);
if (args.some((arg) => !allowed.has(arg)) || new Set(args).size !== args.length || (args.includes('--push') && args.includes('--check'))) {
	throw new Error('Usage: node tools/release.mjs [--database] [--check|--push]');
}
const database = args.includes('--database');
const databaseDockerfile = await readFile(path.join(root, 'deploy/postgres/Dockerfile'), 'utf8');
const postgresVersion = databaseDockerfile.match(/^FROM postgres:(\d+\.\d+)-trixie@sha256:[a-f0-9]{64}$/m)?.[1];
if (!postgresVersion) throw new Error('The database Dockerfile must declare a stable PostgreSQL version.');
const artifact = database ? `postgres-${postgresVersion}-${pkg.version}` : pkg.version;

function run(command, arguments_, capture = false) {
	const result = spawnSync(command, arguments_, {
		cwd: root, encoding: 'utf8', stdio: capture ? ['ignore', 'pipe', 'pipe'] : 'inherit'
	});
	if (result.error) throw result.error;
	if (result.status !== 0) throw new Error(`${command} failed: ${capture ? result.stderr.trim() : result.status}`);
	return result.stdout?.trim() ?? '';
}

if (!/^\d+\.\d+\.\d+$/.test(pkg.version)) throw new Error('Release version must be a stable semver.');
if (run('git', ['status', '--porcelain'], true)) throw new Error('Commit the reviewed release files before building.');
const revision = run('git', ['rev-parse', 'HEAD'], true);
const builder = process.env.TERMINCOUNT_BUILDER || 'termincount-builder-node26';
const platforms = process.env.TERMINCOUNT_PLATFORMS || 'linux/amd64,linux/arm64';
const repository = 'termindiego25/termincount';
const tags = database ? [artifact, `postgres-${postgresVersion}`] : [pkg.version, pkg.version.split('.').slice(0, 2).join('.'), 'latest'];
if (args.includes('--push')) {
	const taggedRevision = run('git', ['rev-parse', `v${pkg.version}^{commit}`], true);
	if (taggedRevision !== revision) throw new Error(`Tag v${pkg.version} must point to HEAD before publication.`);
	const existing = spawnSync('docker', ['buildx', 'imagetools', 'inspect', `${repository}:${artifact}`], { encoding: 'utf8' });
	if (existing.error) throw existing.error;
	if (existing.status === 0) throw new Error(`Refusing to overwrite existing release ${repository}:${artifact}.`);
	if (!/manifest unknown|not found|404 Not Found/i.test(existing.stderr ?? '')) {
		throw new Error(`Cannot establish that the exact release tag is unused: ${existing.stderr?.trim()}`);
	}
}
run('docker', ['buildx', 'inspect', builder, '--bootstrap']);
await mkdir(path.join(root, 'artifacts'), { recursive: true });
const buildArgs = [
	'buildx', 'build', '--builder', builder, '--platform', platforms, '--pull',
	...(database ? ['--no-cache'] : ['--no-cache-filter', 'base,runtime-base']),
	...(database ? ['--file', 'deploy/postgres/Dockerfile'] : []),
	'--build-arg', `VERSION=${pkg.version}`, '--build-arg', `VCS_REF=${revision}`,
	'--build-arg', `BUILD_DATE=${new Date().toISOString()}`,
	'--sbom=true', '--provenance=mode=max',
	'--annotation', `index:org.opencontainers.image.version=${database ? postgresVersion : pkg.version}`,
	'--annotation', `index:org.opencontainers.image.revision=${revision}`,
	'--metadata-file', `artifacts/release-${artifact}.json`,
	...tags.flatMap((tag) => ['--tag', `${repository}:${tag}`])
];
if (args.includes('--push')) {
	buildArgs.push('--push');
} else if (args.includes('--check')) buildArgs.push('--output=type=cacheonly');
else buildArgs.push('--output', `type=oci,dest=artifacts/termincount-${artifact}.oci.tar`);
run('docker', [...buildArgs, '.']);
console.log(args.includes('--push') ? `Published ${repository}:${artifact} (${revision})` : `Verified ${artifact}. Docker Hub was not changed.`);
