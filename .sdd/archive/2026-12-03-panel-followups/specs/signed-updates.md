# SU: signed updates

## SU1: The engine checks a signature

`verifySignature(file, signature, publicKeyPem)` returns true only when `openssl dgst -sha256 -verify` accepts the signature. It uses `/usr/bin/openssl` on the Mac and `openssl` from `PATH` on Linux. With no `openssl` it throws `NotAvailable`.

- *Scenario:* a key pair made in the test: a good signature → true; one changed byte in the file → false; another key's signature → false.
- *Scenario:* the test also runs with the stock macOS `/usr/bin/openssl` (LibreSSL), so the user's Mac can check it.

## SU2: The app refuses an unproven update

Before downloading an installer, the app:
1. fetches `SHA256SUMS-<os>` and `SHA256SUMS-<os>.sig` as bytes;
2. checks the signature with its built-in public key;
3. only then takes the installer's hash from the sums file.

It refuses the update when:
- the release has no `.sig`: `updateNoSignature`;
- the check fails: `updateBadSignature`;
- `openssl` is missing: `updateNoOpenssl`.

Each refusal is worded in en/es and shows the release page link.

- *Scenario:* repository tests with a local signed fixture: good → it downloads; no `.sig`, a wrong signature or changed sums → the error, and the installer is never fetched.

## SU3: One public key

`packaging/release-key.pub` and the app's `releasePublicKey` are the same text.

- *Scenario:* a test compares them.

## SU4: CI signs every release

`release-macos.yml` and `release-linux.yml`:
1. sign the sums file with the `RELEASE_SIGNING_KEY` secret;
2. delete the key file;
3. verify against `packaging/release-key.pub`;
4. upload the `.sig` with the rest.

The step fails when the secret is empty or the check fails. The key is never echoed.

- *Scenario:* a grep shows the step in both workflows, with no `echo`/`cat` of the key, and `rm` of the key file before upload.

## SU5: Documented

- **README Updates bullet:** the sums file is signed with Bodega's release key, and the app checks that signature, so an update proves who built it.
- **`docs/what-bodega-touches.md`:**
  - the `.sig`;
  - `openssl`, under Folders/tools;
  - what happens with no `openssl`.

## SU6: The private key never touches the repo or the chat

Nothing under the repo holds a private key: `grep -rlE -e '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----' .` finds nothing. The user makes the key with their own commands.
