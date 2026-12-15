import { markdown, packageJson } from '@nzyme/eslint';
import { globalIgnores } from 'eslint/config';

// ESLint covers package.json checks and Markdown formatting only (the repo has no Vue); everything else is oxlint's
// (see `.oxlintrc.json`).
export default [
    globalIgnores([
        '**/dist/**',
        '**/*.loc.ts',
        '**/*.loc.js',
        // Agent worktrees are full checkouts of this repo; ESLint does not read .gitignore.
        '.claude/worktrees/**',
        // Agent scratch space, not formatted.
        '.context/**',
        // Xcode output (`make build`, `make test`).
        'build/**',
        // The nzyme submodule is linted by its own config (`lint:nzyme`); without this a directory
        // run would descend into it and pick up `nzyme/eslint.config.mjs`.
        'nzyme/**',
    ]),
    ...markdown(),
    ...packageJson(),
];
