/**
 * Every secret PowerUps uses, for `bun secrets …`. The Apple ones sign and notarize a release, the
 * deploy key publishes it to Homebrew (`docs/RELEASING.md`); a development build needs none.
 */
import { defineSecret } from '@nzyme/secrets/defineSecret.js';

export const APPLE_CERTIFICATE = defineSecret('APPLE_CERTIFICATE', {
    description: 'The Developer ID Application certificate with its private key, a base64 .p12',
});

export const APPLE_CERTIFICATE_PASSWORD = defineSecret('APPLE_CERTIFICATE_PASSWORD', {
    description: "The .p12's export password",
});

export const APPLE_SIGNING_IDENTITY = defineSecret('APPLE_SIGNING_IDENTITY', {
    description: 'The signing identity, "Developer ID Application: Name (TEAMID)"',
});

export const APPLE_ID = defineSecret('APPLE_ID', {
    description: "The Apple Account's email, for notarization",
});

export const APPLE_PASSWORD = defineSecret('APPLE_PASSWORD', {
    description: 'An app-specific password of APPLE_ID, for notarization',
});

export const APPLE_TEAM_ID = defineSecret('APPLE_TEAM_ID', {
    description: 'The Apple Developer team ID',
});

export const HOMEBREW_TAP_DEPLOY_KEY = defineSecret('HOMEBREW_TAP_DEPLOY_KEY', {
    description: 'The private half of a deploy key with write access to kedrzu/homebrew-tap, an OpenSSH key',
});
