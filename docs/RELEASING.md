# Releasing PowerUps

A release is a zip of `PowerUps.app` on GitHub Releases, signed with Developer ID, notarized and
stapled, so macOS opens it without a warning. The Release action builds it into a draft; publishing
the draft is done by hand, and publishing puts it into the Homebrew tap `kedrzu/homebrew-tap`, where
`brew upgrade` finds it.

## Code identity

The Accessibility grant is stored by TCC together with the app's designated requirement, and checked
against the running binary on every launch. `project.yml` sets that requirement instead of Xcode's
default:

```
identifier "dev.kedrzu.PowerUps" and anchor apple generic and certificate leaf[subject.OU] = "36227N57ZP"
```

Any Apple-issued certificate of team `36227N57ZP` satisfies it, so the grant survives a renewed,
rotated or revoked certificate and the switch between Apple Development and Developer ID, and still
refuses a binary signed by anyone else. Xcode's default pinned the leaf certificate's common name:
when the Apple Development certificate was replaced in December 2026, tccd started rejecting the
installed app (`CSSMERR_TP_CERT_REVOKED`), the event tap stopped installing, and System Settings kept
showing the switch on. The Debug build has the same requirement with its own identifier
(`dev.kedrzu.PowerUps.dev`), so the two grants stay separate.

Check a build with `codesign -d -r- <path>/PowerUps.app`.

**A grant made before this requirement must be renewed once.** TCC keeps the requirement it stored at
grant time, which pins the old certificate. After installing the first build with the new requirement:
System Settings → Privacy & Security → Accessibility, select PowerUps, remove it with "−", then switch
the PowerUp on again from the menu (or add `/Applications/PowerUps.app` with "+"). The same for
"PowerUps Dev". `tccutil reset Accessibility dev.kedrzu.PowerUps` removes the row from the terminal.

## Signing per configuration

- **Debug** (`make run`, `make test`): Apple Development, hardened runtime on, `get-task-allow` for the
  debugger.
- **Release** (`make build`, `make install`, `make dist`): Developer ID Application, hardened runtime,
  secure timestamp, no `get-task-allow`. `make install` signs from the login keychain and does not
  notarize: an app built on this machine carries no quarantine, so Gatekeeper never checks it.
- **CI** (`build.yml`): unsigned (`CODE_SIGNING_ALLOWED=NO`); it proves both configurations compile and
  the tests pass.

Why hardened runtime does not conflict with the app: `docs/spec.md`, 6.1.

## Releasing a version

1. Pick the version, `0.2.0`, and run the action from `main`:

   ```sh
   gh workflow run release.yml -f version=0.2.0
   ```

   `.github/workflows/release.yml` checks the secrets, builds on a macOS 26 runner with `make dist`
   (`scripts/dist.sh`): it imports the certificate into a temporary keychain, builds Release with
   `MARKETING_VERSION` set to the version and `CURRENT_PROJECT_VERSION` to the run number, checks the
   designated requirement and the entitlements, notarizes with `notarytool`, staples, and zips. Then it
   creates a draft release `v0.2.0` with `PowerUps-0.2.0.zip` and notes generated from the PR titles.

2. Check the draft under Releases: download the zip, unpack it, move the app to `/Applications` and
   open it; macOS must not warn. `spctl -a -vv /Applications/PowerUps.app` says
   `source=Notarized Developer ID`.

3. Publish the draft. GitHub creates the tag `v0.2.0` at the commit the run built.

4. Publishing starts `.github/workflows/cask.yml`: it downloads the published zip, renders
   `packaging/powerups.rb.tmpl` with its sha256 (`scripts/cask.sh`) and pushes `Casks/powerups.rb` to
   `kedrzu/homebrew-tap` as `powerups 0.2.0`. A draft cannot do this: its zip is not public, so a
   cask pointing at it would fail to download. If the run fails, fix the cause and push the cask
   again with `gh workflow run cask.yml -f version=0.2.0`.

A failed Release run leaves nothing behind but its log; fix the cause and run it again.

### A signed build on this machine

Logged in to the secret store (`bun secrets login`, once per machine):

```sh
bun run release:signed
```

runs `make dist` with the secrets from the store and leaves `dist/PowerUps-<version>.zip`, the same
artifact the action uploads. It needs no certificate in the keychain.

## One-time setup

1. **Export the Developer ID certificate.** Keychain Access → login → My Certificates →
   "Developer ID Application: … (36227N57ZP)", expand it to check the private key is there, then
   Export as `.p12` with a password.

2. **Create an app-specific password** for notarization at
   [account.apple.com](https://account.apple.com) → Sign-In and Security → App-Specific Passwords.

3. **Store everything in the secret store**, the only readable copy (GitHub secrets cannot be read
   back). The keys live in the shared Bitwarden project under the prefix `POWERUPS_`:

   ```sh
   bun secrets login
   base64 -i certificate.p12 | bun secrets set APPLE_CERTIFICATE
   bun secrets set APPLE_CERTIFICATE_PASSWORD --prompt="The .p12's export password"
   bun secrets set APPLE_SIGNING_IDENTITY --prompt="Developer ID Application: Name (36227N57ZP)"
   bun secrets set APPLE_ID --prompt="The Apple Account's email"
   bun secrets set APPLE_PASSWORD --prompt="The app-specific password"
   bun secrets set APPLE_TEAM_ID --prompt="36227N57ZP"
   ```

   Then delete `certificate.p12`.

4. **Set the repository secrets** from the store, which is what the action reads:

   ```sh
   bun secrets run -- sh -c '
     printf %s "$APPLE_CERTIFICATE" | gh secret set APPLE_CERTIFICATE
     printf %s "$APPLE_CERTIFICATE_PASSWORD" | gh secret set APPLE_CERTIFICATE_PASSWORD
     printf %s "$APPLE_SIGNING_IDENTITY" | gh secret set APPLE_SIGNING_IDENTITY
     printf %s "$APPLE_ID" | gh secret set APPLE_ID
     printf %s "$APPLE_PASSWORD" | gh secret set APPLE_PASSWORD
     printf %s "$APPLE_TEAM_ID" | gh secret set APPLE_TEAM_ID'
   ```

   The repository is public: the secrets reach only workflows started from this repository, never a
   pull request from a fork.

5. **The Homebrew tap's deploy key.** The cask workflow pushes with an SSH deploy key that can write
   to `kedrzu/homebrew-tap` and nothing else; its private half is `HOMEBREW_TAP_DEPLOY_KEY`:

   ```sh
   ssh-keygen -t ed25519 -N '' -C "PowerUps cask workflow" -f tap-key
   gh repo deploy-key add tap-key.pub -R kedrzu/homebrew-tap --allow-write --title "PowerUps cask workflow"
   bun secrets set HOMEBREW_TAP_DEPLOY_KEY <tap-key
   gh secret set HOMEBREW_TAP_DEPLOY_KEY <tap-key
   rm tap-key tap-key.pub
   ```

When the Developer ID certificate is renewed, repeat steps 1, 3 (`APPLE_CERTIFICATE` and its password)
and 4. Installed copies keep their grant: the designated requirement does not name the certificate.
