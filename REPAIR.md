# Repair and waterless building (experimental)

The normal builder remains non-destructive. Before confirming a project, use
`usb_host repair on` and explicitly confirm only if you intend to repair the
specified building footprint. Repair mode reserves entire vertical columns,
with fewer material slots per worker to leave room for recovered items. It does
not clear the whole schematic's air volume or travel routes.
Only ordinary allowlisted blocks in the worker's own planned column may be
removed; unknown blocks, containers, machines and unplanned obstructions stop
the worker. Water is never collected or targeted for digging. A Mining Turtle
with a suitable pickaxe and an Ender Modem is required to dig.

A matching target block is accepted without replacing it. To inspect an
obstructed lower target, repair mode may temporarily open correct planned
blocks above it, including intact blocks whose hidden lower neighbors cannot
be inspected from outside. Openings are recorded before digging and restored
from the reserved materials in bottom-up order. A worker cannot return from
an unfinished task with a recorded opening. Pause or interrupted power can
leave a temporary opening until that task resumes; keep the checkpoints and
do not manually clear the inventory. No automatic clearing of unknown terrain.
As with the previous builder, do not place a project over depot, parks, existing
machines, other structures or a shared player area. Confirm the footprint
and permissions before starting.

## Import modes

```text
usb_host import NAME RAW_GITHUB_URL waterless
```

This explicitly excludes water/flowing water and non-block entities. Other
unsupported block states still cause the import to stop and write
`usb_import_report.txt`; no silent substitution. The extended USB2 palette
counts double slabs as two real inventory slabs. Bottom slabs, panes, fences,
leaves (persistent placed state), and supported gravity blocks have additional
placement checks. Old USB1 plans remain readable. A mismatch stops the worker;
specialized placement mechanics still need an in-game test.

For an explicitly incomplete first structural pass, if acceptable:
```text
usb_host import NAME RAW_GITHUB_URL structure
```
Type YES to exclude remaining unsupported blocks. Review `usb_import_report.txt`
and finish those locations separately. This is not a full exact reproduction.

The checked modern building is 167 x 185 x 101 blocks. The structural mode
imports 421,840 planned blocks, excludes 100,501 water blocks, 10 non-block
entities and 1,512 other unsupported blocks (top slabs, redstone orientation,
tall plants, etc.). Its compact plan is 435,829 bytes. Repair mode partitions
the complete planned columns into 2,011 batches at the tested example origin;
the actual count depends on placement. The exact material manifest includes
the unsupported finishing items as well. In a height-256 world, origin Y must
leave room for all 185 levels plus flight clearance.

Host and workers must use the updated programs for USB2 and repair mode. Old
workers are rejected for these modes rather than allowed to use stale logic.
Only update while parked and without active jobs. The local physical mock
verified a missing lower block, two recorded temporary openings, restoring
the column after an injected reboot, a two-slab placement, an untouched
correct isolated block, and safe return. Actual server placement and
permissions remain unverified.

See [MATERIAL-PREP.md](MATERIAL-PREP.md) for the separate 1–4 Crafty Turtle
material host, condenser rules and read-only inventory planning.
