# Changelog

## Unreleased

- Docs: HOW-IT-WORKS says what `UnloadImage()` does for an image without an unload handler (`EFI_UNSUPPORTED`, pages stay allocated, so the reservation fails too) and what that would mean for the two saved statuses. It also says that the statuses live only in a volatile variable and that no capture is kept in the repository. No change to the driver.
- Release zip: it now holds `LICENSE` next to `LegionCbmrFix.efi`. The zip is made by `tools/package.sh`, which fails when a file is missing, and CI builds it and runs `tests/package_test.sh` on every push. The 1.0.0 zip has no `LICENSE`.

## 1.0.0 (2026-10-17)

- First public release. Same code that has run on the Legion 5 15IAX10 since 2026-10-16; adds a reproducible build (`/Brepro`), `tools/cbmr-status.sh` and the docs.
