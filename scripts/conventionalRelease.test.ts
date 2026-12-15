import { expect, test } from 'bun:test';

import { checkTitle, getCommitBump, nextVersion } from './conventionalRelease.js';

test('feat bumps minor, fix and perf bump patch, the rest releases nothing', () => {
    expect(getCommitBump({ title: 'feat(menu): add a row', body: '' })).toBe('minor');
    expect(getCommitBump({ title: 'fix: close the right window', body: '' })).toBe('patch');
    expect(getCommitBump({ title: 'perf: poll less', body: '' })).toBe('patch');
    expect(getCommitBump({ title: 'docs: explain the tap', body: '' })).toBe('none');
    expect(getCommitBump({ title: 'chore(deps): bump nzyme', body: '' })).toBe('none');
});

test('a breaking change bumps major, by "!" or by the footer', () => {
    expect(getCommitBump({ title: 'feat!: drop macOS 26.0', body: '' })).toBe('major');
    expect(getCommitBump({ title: 'fix(menu)!: rename a row', body: '' })).toBe('major');
    expect(getCommitBump({ title: 'refactor: move settings', body: 'Details.\n\nBREAKING CHANGE: reset prefs' })).toBe(
        'major',
    );
});

test('a title from before the convention releases nothing', () => {
    expect(getCommitBump({ title: 'Ikona projektu dla Paseo', body: '' })).toBe('none');
});

test('one release takes the largest bump, not the sum', () => {
    const commits = [
        { title: 'fix: a', body: '' },
        { title: 'feat: b', body: '' },
        { title: 'feat: c', body: '' },
    ];
    expect(nextVersion({ current: '0.1.4', commits })).toBe('0.2.0');
    expect(nextVersion({ current: '1.2.3', commits: [{ title: 'fix: a', body: '' }] })).toBe('1.2.4');
    expect(nextVersion({ current: '1.2.3', commits: [{ title: 'feat!: a', body: '' }] })).toBe('2.0.0');
});

test('the first release starts from 0.0.0', () => {
    expect(nextVersion({ current: '0.0.0', commits: [{ title: 'feat: first', body: '' }] })).toBe('0.1.0');
});

test('nothing releasable gives null', () => {
    expect(nextVersion({ current: '0.1.0', commits: [{ title: 'ci: tweak', body: '' }] })).toBeNull();
    expect(nextVersion({ current: '0.1.0', commits: [] })).toBeNull();
});

test('check-title accepts the allowed types and refuses the rest', () => {
    expect(checkTitle('feat(full-screen): keep a window in full screen')).toBeNull();
    expect(checkTitle('fix!: drop the old menu')).toBeNull();
    expect(checkTitle('feature: something')).toContain('is not one of');
    expect(checkTitle('Add a thing')).toContain('Conventional Commits');
    expect(checkTitle('feat:missing space')).toContain('Conventional Commits');
});
