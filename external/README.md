# external/ — local-only inputs

This directory is for operator-supplied files and local upstream checkouts. It is ignored by git, except for this README and `blobs/.gitkeep`.

## Rules

- Put Apple firmware and image inputs under `external/blobs/`.
- Register every file under `external/blobs/` in `manifests/blobs.json`.
- Never commit firmware, SHSH blobs, IM4M tickets, calibration data, or device identifiers.
- Do not place exploit tool source here and then add it to a commit. Keep the external entry tool outside the repository.
- Use `python3 scripts/verify_blobs.py` before every device run.

Typical local layout:

```text
external/
├── README.md
├── blobs/
│   ├── .gitkeep
│   ├── n104-ibss-<version>/
│   ├── n104-devicetree-<version>/
│   └── n104-im4m-<version>/
└── usbliter8/          external tool checkout or release, not committed
```

The exact input set depends on the pinned IPSW route chosen at M1.
