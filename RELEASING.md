# Releasing MarkOut

MarkOut ships code that runs on other people's computers, so every release is versioned,
hashed and published from GitHub, and the installer refuses a file that doesn't match.

## How a download is protected

- `install.ps1` pins one version and the SHA-256 of that version's `markout.ps1`.
  It downloads from the GitHub Release for that version, checks the hash, and installs
  nothing if it doesn't match.
- The Release workflow publishes `markout.ps1`, `install.ps1` and `SHA256SUMS`, and
  attaches a signed build provenance attestation to each one. Anyone can check that a
  file was built by this repository's workflow with
  `gh attestation verify markout.ps1 --repo jonwadsworth/MarkOut`.
- `tools/check-pins.sh` runs on every push and fails if the version, the hash or the
  install page fall out of step with `markout.ps1`, or if a `vendor/` script no longer
  matches its integrity attribute in `index.html`.
- The web app loads its Markdown parser and DOMPurify from `vendor/` (exact versions,
  with Subresource Integrity), sanitizes all generated HTML, and sets a Content Security
  Policy that allows scripts only from this site and the Umami analytics host.

## Cutting a release

1. Change `markout.ps1` and bump its `# Version:` line.
2. In `install.ps1`, set `$Version` to the same version and `$ScriptSha256` to the output
   of `sha256sum markout.ps1`.
3. In `install.html`, update the version in the download link and the one-liner, and the
   SHA-256 shown under the download button.
4. Run `tools/check-pins.sh`. Commit and merge.
5. Tag the merge commit `vX.Y.Z` and push the tag. The Release workflow publishes it.
6. Deploy the site to markout.cloud only after the release exists, because the install
   page links to it.

## Adding a code signature (Authenticode)

The SHA-256 pin already stops a tampered file from being installed. An Authenticode
signature adds a named publisher that Windows itself checks and shows, and lets the
script run on machines set to the `AllSigned` execution policy. Options:

- **Azure Artifact Signing** (formerly Trusted Signing): roughly USD 10 a month, real
  Authenticode trusted by Windows, can sign inside GitHub Actions. Certificates rotate
  often, so `install.ps1` checks the signer's name, not a thumbprint.
- **OV code-signing certificate** from a commercial CA: a few hundred USD a year, and the
  key must live on a hardware token or cloud HSM.
- **Self-signed certificate**: free, but Windows does not trust it, so it adds little
  beyond the SHA-256 pin.
- **Sigstore cosign or minisign**: free, but every user would need an extra tool to
  verify, which doesn't fit a one-line PowerShell install.

Once a signing method is chosen: sign `markout.ps1` before step 2 above (signing changes
the file, so hash the signed file), and set `$ExpectedSigner` in `install.ps1` to the
certificate's common name. The installer then also requires a valid signature from that
signer.
