import { bitwarden } from '@nzyme/bitwarden/bitwarden.js';
import { defineService } from '@nzyme/ioc/Service.js';
import { cached } from '@nzyme/secrets/cached.js';
import type { SecretsProvider } from '@nzyme/secrets/commands/SecretsCommandsOptions.js';
import { getSecretDefinitions } from '@nzyme/secrets/getSecretDefinitions.js';

import * as secrets from './secrets.js';

/** The Bitwarden Secrets Manager project, shared with the owner's other repos. */
const PROJECT_ID = '41fe22b4-53d3-4302-b97b-b4f601003c79';
/** Keeps this repo's login apart from the other repos' on this machine. */
const KEYCHAIN_SUFFIX = 'powerups';
const CACHE_TTL_MS = 8 * 60 * 60 * 1000;

/**
 * The secrets of `secrets.ts` in Bitwarden, the only readable copy (GitHub secrets cannot be read
 * back). The project is shared with other repos, so this repo's keys carry the prefix `POWERUPS_`.
 */
export const PowerUpsSecrets = defineService<SecretsProvider>({
    name: 'PowerUpsSecrets',
    setup: () => {
        const store = cached(bitwarden({ project: PROJECT_ID, prefix: 'POWERUPS_', keychainSuffix: KEYCHAIN_SUFFIX }), {
            ttl: CACHE_TTL_MS,
        });
        return { stores: [store], target: () => store, secrets: getSecretDefinitions(secrets) };
    },
});
