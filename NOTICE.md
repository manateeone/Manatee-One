# NOTICE — scope, provenance, licensing, redaction

## What this repository is

Manatee One is a **documented, redacted build recipe**: three patches, three launcher
scripts, and the playbook that explains them. It exists so that someone else with the
same class of hardware can reproduce the result.

## What is deliberately NOT here

No compiled binaries. No `D3D12Core.dll` or any other SDK redistributable (fetch the
Agility SDK yourself from Microsoft — the README says where). No shader/pipeline caches.
No run logs, no crash dumps, no save files, no captures. And no game material of any
kind: no title name, no title identifier, no title file names, no paths to a title, and
nothing derived from a dump or a capture. That rule is absolute in this repository and
in anything derived from it — see `README.md` → *Contributing and redaction rules*.

## Licensing

| Part | License |
| --- | --- |
| `patches/`, `launchers/` — modifications of the upstream runtime and its launchers | **GNU GPL-3.0**, as the works they modify (verbatim text in `LICENSE`) |
| `README.md`, `NOTICE.md`, `patches/README.md`, the logo in `assets/` — our original writing and art | **Creative Commons Attribution 4.0** (`LICENSE-docs`) |

**Modifications marking (GPL-3 §5a).** The patches and launchers here are modified
versions of works by the upstream authors, modified by the Manatee One contributors on
**2026-11-28 and 2026-11-29**, and released under GPL-3.0 as §5b/§5c require. What was
changed, by whom, and from where:

| File | Change | Source of the change |
| --- | --- | --- |
| `patches/000-agility-sdk-and-own-upscaler.patch` | Agility SDK exports + the title's own temporal upscaler path (the two things without which nothing runs) | fxceless-lineage work, 2026-11-28 |
| `patches/001-texture-drop-mips.patch` | `VICTORY_TEXTURE_DROP_MIPS` / `VICTORY_TEXTURE_KEEP_SIDE` | ported from **Dathinel/victory-4gb** (after miaohaixiang1-netizen), 2026-11-28 |
| `patches/002-fidelityfx-upscaler-dir.patch` | `VICTORY_FIDELITYFX_DIR` — replace the title's upscaler DLL from a folder of your own | the pattern of **Mikulovefirefly/VIctory-GTX1080Ti**, 2026-11-28 |
| `launchers/*.cmd` | redacted copies of the champion launchers, plus the measured 4 GB profile | Manatee One, 2026-11-29 |

**Corresponding source (GPL-3 §6).** The patches apply to the public upstream tree
`fxceless/victory-fork` (GPL-3.0); apply them with `git apply` from that tree's root.
The techniques behind the levers come from the public forks named in `README.md`
(Part 8) — those are their work, named and credited there.

## The logo

`assets/manatee-logo.png` is original art made for this project (a manatee in a helmet,
Vice City palette). It is released under CC BY 4.0; keep the attribution when you reuse
it.

## No warranty

The patches and scripts are provided "as is", without warranty of any kind, per GPL-3
§15–16. They were measured on one machine (a 4 GB NVIDIA card, 16 GB RAM, Windows 11)
and reproduced nowhere else yet.