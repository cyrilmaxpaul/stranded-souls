# Security Policy — Stranded Souls

This is an **offline, single-player** game. It makes **no network calls**, collects
no telemetry, and sends no data off the device. There are therefore **no server API
keys** in this repository, and there never should be.

The real leak vectors for a mobile game are **signing credentials** and **save
integrity**. Both are handled deliberately below.

## 1. Signing credentials must never be committed

Android/iOS release signing uses secret material that would let an attacker publish
malware under your identity if leaked. These are excluded by `.gitignore` and must
stay that way:

- `export_presets.cfg` — Godot writes the **keystore path and passwords in plaintext**
  into this file. It is gitignored. Use `export_presets.cfg.example` as a template;
  fill real values only in your local, untracked `export_presets.cfg`.
- `*.keystore`, `*.jks`, `*.p12`, `*.pem` — Android/Java signing keystores.
- `*.mobileprovision`, `*.p8`, `*.cer`/`*.der` — iOS provisioning & Apple keys.
- `/secrets/`, `.env*`, `*.secret` — any other local secret material.

**Generating an Android keystore (local only, never commit the output):**
```
keytool -genkey -v -keystore stranded-release.keystore \
  -alias stranded -keyalg RSA -keysize 2048 -validity 10000
```
Store the keystore and its passwords in a password manager or CI secret store —
**not in the repo**. In CI, inject them as masked environment variables / secrets.

## 2. Save files are encrypted with a per-device key

`autoload/save_manager.gd` writes saves with `FileAccess.open_encrypted_with_pass()`.
The password is **derived at runtime and never hardcoded in source**:

- Primary source: a hash of `OS.get_unique_id()` (unique per device).
- Fallback (platforms where `get_unique_id()` is empty): a random 32-byte secret is
  generated once and stored under `user://` (on-device app data, outside this repo),
  then reused.

Consequences:
- Save files cannot be read or hand-edited as plain text.
- Saves are bound to the device that created them (acceptable for this prototype).
- **Note:** a determined attacker with full device access can still recover a local
  single-player save — true anti-tamper is impossible client-side. This is
  prototype-appropriate hardening, not DRM.

## 3. If you ever add networking later

- Never hardcode secrets in GDScript or scene files (they ship inside the exported
  `.pck` and are trivially extractable).
- Keep secrets server-side; the client should only ever hold short-lived tokens.
- Re-review this document before shipping any build that touches the network.

## Reporting

For a prototype there is no formal process — raise issues directly with the
maintainer.
