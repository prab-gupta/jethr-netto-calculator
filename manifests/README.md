# manifests/

Machine-readable inputs for the checks.

## `blobs.json`

Allow-list for files under `external/blobs/`. The committed list is **empty** because the project ships no firmware.

Required fields for each entry:

```json
{
  "id": "n104-ibss-example",
  "path": "n104-ibss-example",
  "sha256": "64 lowercase hex characters",
  "size_bytes": 1234,
  "source_url": "https://example.invalid/source-page",
  "ipsw_product": "iPhone12,1",
  "ipsw_version": "16.4",
  "ipsw_build": "20E247",
  "license": "Apple EULA; user-supplied only",
  "redistribution": "user-supplied-only",
  "role": "ibss",
  "notes": "Local extraction only; never commit this file."
}
```

Rules:

- `redistribution` must be `user-supplied-only`.
- `path` is relative to `external/blobs/`, uses forward slashes, and has no `..`.
- Every file under `external/blobs/` must be listed, except `.gitkeep`.
- Hashes are checked by `scripts/verify_blobs.py`.

## `upstreams.json`

Pins for source projects and image baselines. Each entry has a kind, URL, revision, version, license, role, and status.

- `kind: git` needs a 40-character commit hash when pinned.
- `kind: archive` needs a 64-character SHA-256 when pinned.
- `status: unpinned` is allowed for planning and is reported as a warning.
- `scripts/verify_pins.py --require` fails on any unpinned entry or missing license. Real builds use that mode.

All seven entries are pinned as of 2026-12-26 (see `docs/07-decisions.md`). The five upstream git trees were checked against the live repositories. The entry-tool mirror has no license file and is under a court injunction; its pin rests on the owner's personal-use decision (D-002), not on a license. The GSI archive hash was verified against the value published on the Android Developers release page. Do not use a branch name in place of a commit.
