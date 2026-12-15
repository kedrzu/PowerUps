/**
 * The version a push to `main` releases, from the Conventional Commits since the last `v*` tag
 * (`docs/RELEASING.md`). `main` takes only squash-merged pull requests, so each commit's title is a
 * PR title, which `check-title` validates on the pull request.
 *
 *   bun scripts/conventionalRelease.ts version             the next version, or nothing to release
 *   bun scripts/conventionalRelease.ts check-title <title>  fails on a title that is not conventional
 */
import { appendFileSync } from 'node:fs';

import { $ } from 'bun';

const TITLE_PATTERN = /^(?<type>[a-z]+)(?:\((?<scope>[a-z0-9-]+)\))?(?<breaking>!)?: (?<summary>\S.*)$/;
const BREAKING_FOOTER_PATTERN = /^BREAKING[ -]CHANGE: /m;
const VERSION_PATTERN = /^(\d+)\.(\d+)\.(\d+)$/;

/** How far a commit moves the version. */
export type ReleaseBump = 'major' | 'minor' | 'patch' | 'none';

/**
 * A commit on `main`, as `git log` gives it.
 */
export interface ReleaseCommit {
    title: string;
    body: string;
}

/**
 * Options of {@link nextVersion}.
 */
export interface NextVersionOptions {
    /** The last released version, `0.0.0` when nothing was released yet. */
    current: string;
    commits: ReleaseCommit[];
}

/**
 * The version to release after `current`, or `null` when no commit is a `feat`, `fix`, `perf` or
 * breaking change. One release takes the largest bump among its commits, not their sum.
 */
export function nextVersion(options: NextVersionOptions): string | null {
    const match = VERSION_PATTERN.exec(options.current);
    if (match == null) {
        throw new Error(`'${options.current}' is not a version like 0.2.0`);
    }

    const [major, minor, patch] = [Number(match[1]), Number(match[2]), Number(match[3])];
    let bump: ReleaseBump = 'none';
    for (const commit of options.commits) {
        bump = largerBump(bump, getCommitBump(commit));
    }

    if (bump === 'major') {
        return `${major + 1}.0.0`;
    }

    if (bump === 'minor') {
        return `${major}.${minor + 1}.0`;
    }

    return bump === 'patch' ? `${major}.${minor}.${patch + 1}` : null;
}

/**
 * The bump of one commit. A title that is not conventional (history from before the convention)
 * releases nothing rather than failing every later release.
 */
export function getCommitBump(commit: ReleaseCommit): ReleaseBump {
    const groups = TITLE_PATTERN.exec(commit.title)?.groups;
    if (groups == null) {
        return 'none';
    }

    if (groups.breaking != null || BREAKING_FOOTER_PATTERN.test(commit.body)) {
        return 'major';
    }

    switch (groups.type) {
        case 'feat':
            return 'minor';
        case 'fix':
        case 'perf':
            return 'patch';
        default:
            return 'none';
    }
}

/**
 * Why a PR title cannot become a commit on `main`, or `null` when it can.
 */
export function checkTitle(title: string): string | null {
    const groups = TITLE_PATTERN.exec(title)?.groups;
    if (groups == null) {
        return `'${title}' is not '<type>(<scope>): <summary>' (Conventional Commits)`;
    }

    // The types `git-workflow` allows.
    const types = ['feat', 'fix', 'perf', 'refactor', 'docs', 'test', 'style', 'build', 'ci', 'chore', 'revert'];
    if (groups.type == null || !types.includes(groups.type)) {
        return `'${groups.type}' is not one of ${types.join(', ')}`;
    }

    return null;
}

function largerBump(a: ReleaseBump, b: ReleaseBump): ReleaseBump {
    const order: ReleaseBump[] = ['none', 'patch', 'minor', 'major'];
    return order.indexOf(a) >= order.indexOf(b) ? a : b;
}

async function printNextVersion() {
    const tags = (await $`git tag --list ${'v*'} --sort=-v:refname`.text()).split('\n').filter(tag => tag !== '');
    const lastTag = tags.find(tag => VERSION_PATTERN.test(tag.slice(1)));
    const range = lastTag == null ? 'HEAD' : `${lastTag}..HEAD`;
    // The unit (`%x1f`) and record (`%x1e`) separators never occur in a commit message.
    const log = await $`git log --format=%s%x1f%b%x1e ${range}`.text();
    const commits: ReleaseCommit[] = [];
    for (const record of log.split('\u001e')) {
        const [title = '', body = ''] = record.replace(/^\n/, '').split('\u001f');
        if (title !== '') {
            commits.push({ title, body });
        }
    }

    const current = lastTag?.slice(1) ?? '0.0.0';
    const version = nextVersion({ current, commits });
    console.log(
        version == null
            ? `Nothing to release since ${lastTag ?? 'the first commit'}.`
            : `Release ${version} (from ${current}).`,
    );

    const output = process.env.GITHUB_OUTPUT;
    if (output != null && output !== '') {
        appendFileSync(output, `version=${version ?? ''}\n`);
    }
}

// oxlint-disable-next-line nzyme/no-module-state -- the script's entry point, run only when it is executed, not imported.
if (import.meta.main) {
    await runCommand(process.argv.slice(2));
}

async function runCommand([command, ...args]: string[]) {
    switch (command) {
        case 'version':
            await printNextVersion();
            break;
        case 'check-title': {
            const error = checkTitle(args.join(' '));
            if (error != null) {
                console.error(error);
                process.exit(1);
            }
            break;
        }
        default:
            console.error('usage: bun scripts/conventionalRelease.ts version | check-title <title>');
            process.exit(2);
    }
}
