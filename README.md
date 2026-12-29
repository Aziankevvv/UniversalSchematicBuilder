# Universal Schematic Builder — v0.1 test release

Build Minecraft 1.12.2 Alpha `.schematic` files with real ComputerCraft Turtles.
Designed for Tekkit SMP 1.0.5 / CC:Tweaked 1.89.2 with Plethora.
A new project can be imported directly from GitHub without running a converter on your real PC.

**First test on a small, empty building site.** This is a new builder, not an update to Eclipse Luna.
The active Eclipse Luna build and its checkpoints are never rewritten. Do not run both builders on the same fleet at once.

## What you need

| Item | Quantity | Purpose |
| --- | ---: | --- |
| Advanced Computer | 1 | Dedicated construction host |
| Ender Modem | 1 on host + 1 per Turtle + 4 for GPS | Wireless communication across the construction area |
| Advanced or normal Turtle | 1–64 | Construction workers; no crafting upgrade required |
| Computer with modem | 4 | GPS stations, non-coplanar positions in the same dimension |
| Crystal Chest or equivalent inventory | 1–16 | Exclusive pickup, fuel and return docks, minimum 32 slots |
| Wired Modem Block | 1 per dock + resource inventory + connection at host | Plethora inventory network |
| Networking Cable | As required | Connect inventories to host |
| Coal Block | At least 1 initial block per Turtle + renewable stock | 800 fuel per block |
| Resource storage chests / supported condensers | As required | All materials reported by the project planner |
| Chunk Loaders or a player following the fleet | As required | Keep GPS, host, depot, route and current region server-loaded |
| Advanced Monitor | Optional | Host dashboard |
| Computronics Chat Box | Optional | Owner-only commands received from nearby chat |
| Neural Interface + Neural Connector + Overlay Glasses module + Ender Modem | Optional | World-space preview in worn interface |
| Advanced Ender Pocket Computer | Optional | Text placement preview (not glasses unless using a Neural Interface) |

You need build permissions and enough free space and fuel. Use the actual Minecraft XYZ coordinates, not estimates.
[GPS setup guide](https://tweaked.cc/guide/gps_setup.html). GPS is not a chunk loader.

## 1. Choose your installation

### A. New installation — any player

On the new construction host:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_new.lua
```

This launches the guided setup. Click **START SETUP** or press S. Enter:
1. Every worker's own ComputerCraft ID (run `id` on each Turtle), separated by spaces. Do not include the host, GPS stations or Pocket ID.
2. First park XYZ and number of columns. Parks are a two-block-spaced grid, with two-block spacing on X and Z.
3. Number of loading chests (1–16), each exact wired peripheral name and actual chest XYZ (not the Turtle position one block above).
4. Optional preview computer ID and resource inventories. Use `peripherals` to identify peripheral names.
5. Verify the printed ID/park assignments and confirm YES. Put each worker at its exact assigned park.

#### Example computer IDs for a different installation

| Example ID | Device | What the number means |
| --- | --- | --- |
| `2000` | Host computer | The construction controller's own computer ID. All workers and the preview connect to this ID. |
| `2001` | Worker Turtle 1 | The first Turtle's own unique computer ID. |
| `2002` | Worker Turtle 2 | The second Turtle's own unique computer ID. |
| `2003` | Pocket / preview computer | The optional preview device's own computer ID. Authorize this ID on the host. |

Run `id` on each device to discover its real number. These are illustrative IDs only. In this example, enter `2001 2002` in the worker ID field and `2003` in the preview ID field. On both Turtles use `wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua worker 2000`. On the Pocket run `usb_preview 2000` after installing the preview program. The argument `2000` is the **host ID**, not the individual Turtle or Pocket ID. Do not enter chest peripheral suffixes, GPS coordinates, or rotations in the computer ID fields.

Add more resource chests after setup using:
```text
usb_host store minecraft:ironchest_crystal_123
```

For ProjectE, register explicitly, not as ordinary stock:
```text
usb_host condenser projecte:condenser_123 minecraft:quartz_block@0
```

The MK1 rule only takes matching target material from slots 2–91; MK2 only uses the output section (43–84). For an unfamiliar condenser layout, use an ordinary intermediate chest instead.

### B. Existing Eclipse Luna fleet (preconfigured profile)

The preconfigured example contains **64 workers, 16 loading docks** and chat owner `Aziankevvv`. These are the exact IDs for this specific existing installation, not mandatory IDs for other players:

| Example ID(s) | Device | Description |
| --- | --- | --- |
| `6945` | Host | The central construction computer. Install the host program here and use this ID when registering all workers and connecting the preview. |
| `6944` | Worker | The first original Turtle's individual ID. |
| `6946`–`6952` | Workers | Seven additional original Turtles. Each number identifies one Turtle. |
| `6954`–`6970` | Workers | Seventeen more Turtles, for a total of 25. |
| `6972`–`7010` | Workers | Thirty-nine additional Turtles, bringing the total to 64. |
| `6953` | Pocket / preview | The Advanced Ender Pocket Computer. This is not a building worker; authorize its own ID for the preview. |

For example, on Turtle `6944` or Turtle `6972`, the worker installer still receives **6945** because that is the host it contacts. The program identifies each worker from its own ComputerCraft ID automatically. On Pocket `6953`, run `usb_preview 6945`. If using Overlay Glasses on a Neural Interface with a different ID, authorize that device instead using `usb_host preview YOUR_NEURAL_ID`.

The `install_eclipse.lua` import is specific to this preconfigured fleet. For other IDs, choose the guided New Setup and enter the actual worker and preview IDs. Do not type a range unless a command explicitly supports one; in the New Setup worker field list individual IDs separated by spaces.

It reads the actual saved Eclipse park assignments, dock names and coordinates, and registered resource inventories directly from the selected host's Eclipse Group checkpoint. It does not guess the ID-to-park order and does not change the old checkpoint.

**Only switch after all 64 Turtles are back at their parks, Eclipse is paused, its dock/return leases are finished, and all worker inventories are empty.** If the importer refuses, do not delete the Eclipse state or bypass its checks. Stop all running Eclipse programs including automatic startup loops before starting the new builder.

On **host 6945**, not a Turtle:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_eclipse.lua
```

To explicitly switch the host startup to the new builder and preserve the original startup as a backup:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_eclipse.lua SWITCH
```

If setup already exists, use the existing USB programs; do not re-import. The old Eclipse programs and checkpoints remain on disk. A separate `usb_*` checkpoint namespace is used.

### 2. Register each Turtle once

Start the host so it can accept registrations:
```text
usb_host run
```

On each new USB worker, while at its assigned park, supply initial fuel (one coal block recommended) and run this one installer command with your actual host ID.

Fresh worker:
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua worker 6945
```

Existing Eclipse worker, after its old program is stopped:
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua worker 6945 SWITCH
```

Replace 6945 with your own host ID when using a different installation. The installer stores the original startup as a backup when SWITCH is selected, installs the USB worker, checks GPS and registers the worker, then reboots into the new startup. The old program and checkpoint files remain. This is necessary once because the previous Eclipse updater only understands its own program. Once USB registration is complete, use the **central updater** for all future USB worker updates.

Verify all workers are online. The host command `usb_host positions` lists the actual IDs and parks. A Turtle at the wrong park refuses registration.

## 3. Import a schematic from GitHub

Upload your `.schematic` to a GitHub repository accessible to Minecraft HTTP. Open the file and copy its **Raw** URL, which starts with `https://raw.githubusercontent.com/`. The GitHub web-page URL is not the raw file.

At the paused host shell (P then Q, or Ctrl+T when needed), import a named project:

```text
usb_host import Pavilion https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/examples/Crystal-Pavilion.schematic
usb_host projects
usb_host select Pavilion
```

The example is a small asymmetric 7 x 5 x 9 glass pavilion with 206 planned blocks. It is intended for a supervised test. The host decompresses GZIP, validates NBT and registry metadata, converts the blueprint to an inert compact plan, and stores the project locally. No Python installation is required. Never download or execute untrusted Lua in place of a schematic.

A new project may be selected after the previous confirmed project completes. Unconfirmed projects can be switched without starting construction.

## 4. Set location and view the projection

Use the **lower northwest corner of the rotated footprint** as the origin. Y is the height. Rotation is 0, 90, 180 or 270 degrees clockwise around Y; optional `mirror` mirrors the original X axis before rotation. The planner uses actual rotated coordinates.

```text
usb_host place 2150 160 6200 90
usb_host plan
```

Replace the example coordinates with an empty area away from your depot and existing structure. The host rejects a footprint containing a depot or park column and requires clear air above the highest block (cruise up to Y255). **It cannot scan the entire building site for obstructions**, and it never automatically clears or digs existing blocks.

### Optional: glasses projection

Equip the Neural Interface, insert Overlay Glasses into its module slot and an Ender Modem into a peripheral slot, then open its Neural Connector terminal. Run `id` there — this ID can differ from the Pocket's ID. On the host, use `usb_host preview YOUR_NEURAL_ID` while paused and idle, then `usb_host run`.

On the Neural Interface computer (or Pocket for coordinate-only text preview):
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua preview
usb_preview 6945
```

A blue translucent wireframe shows the rotated dimensions and a yellow box identifies the origin. Up to 192 nearby block runs are projected as translucent boxes, not millions of individual textured blocks. The view refreshes while you walk; Q exits and removes the overlay. Confirm GPS alignment while stationary before building. Plethora's eye-positioned Neural Modem and glasses use the same coordinate basis in 1.12.2-1.2.3. An optional second argument applies a manual Y calibration offset if needed. Large previews are bounded for performance and render distance, not a fully textured Schematica printer.

### Optional: coordinates by Minecraft chat

Connect a Computronics Chat Box to the host in the same loaded area. For a new user, set their exact Minecraft username while paused:
```text
usb_host chatowner YourMinecraftName
usb_host run
```

The preconfigured profile defaults to Aziankevvv. Commands are accepted only from the registered username in Computronics' `chat_message` event. Use normal chat (not a slash-command):
```text
!build place 2150 160 6200 90
!build place 2150 160 6200 180 mirror
!build confirm
!build start
!build pause
!build depot
```

`place` changes the unconfirmed project preview only; `confirm` freezes placement; `start` is separate and checks every registered worker is online. No messages are broadcast by the builder. A regular Chat Box only receives messages within its configured range; use the local chat box or the terminal when out of range. Stop authorization with `usb_host chatowner off`. Rednet is not encrypted.

## 5. Confirm and build

At the host shell, review the material list and exact location:
```text
usb_host plan
usb_host confirm
usb_host run
```

Type YES when confirming. Press S only after verifying the preview, sufficient resources, server-loaded travel path and displayed work chunks. The first release schedules disjoint row strips in up to 5 x 5 chunk work windows. Each batch uses at most 15 material stacks plus fuel; 16 dock leases can coexist and the host stages exact materials before pickup. Work in separate strips is parallel, while high-altitude long-distance flights use a conservative exclusive lane for collision avoidance. Local moves inside an assigned row run below the shared lane. This prioritizes safe testing over the tuned speed of the older Eclipse-specific choreography.

| Key | Action |
| --- | --- |
| S | Start / resume |
| P | Pause at current position |
| D | Drain already assigned tasks, return workers to their parks, then pause (does not interrupt a half-built task or pickup) |
| N | Next worker page |
| Q | Pause and exit host dashboard |

Each worker checkpoints its task, cursor, fuel/loading phase, travel reservation and heading probe. Host checkpoints contain task ownership, dock and flight leases, completed batches and placement. If power fails just after a block was placed, the worker verifies that exact block before moving on. Existing correct blocks are accepted if accessible; an unexpected block or uncertain GPS stops that worker rather than digging. On restart use the same files, keep chunks loaded, and restart or resume if needed. Never delete `usb_host_state.*` or `usb_worker_state.*` or change the project bytes mid-build.

The next work region pauses by default so you can load the correct chunks. If you have reliable server-side chunk loading, `usb_host autoalign on` enables automatic progression; optional `off` restores manual confirmation. Loaded/rendered client chunks alone are not proof that the server ticks every Turtle.

## 6. Update all workers centrally

D to drain active batches and return the fleet, wait until paused and clear of all leases, then exit host dashboard to the shell. Update host code by downloading to temporary filenames and replacing only the USB program files after a successful download (preserve all state). For worker updates:
```text
usb_host updateworkers
usb_host run
```

The updater checks file bytes and Lua syntax, updates registered parked workers, and reports INSTALLED / ALREADY / ERROR / OFFLINE. The default USB startup recovers an interrupted two-file update. Already configured workers do not need another setup. A turned-off Turtle cannot be woken by an Ender Modem alone.

## Compatibility and limitations

- Supports legacy Minecraft 1.12.2 Alpha `.schematic`, including GZIP, standard numeric IDs, SchematicaMapping, AddBlocks (Schematica/MCEdit layouts), and legacy Add. Newer `.schem` and `.litematic` are not accepted.
- First release supports common rotation-invariant building blocks (concrete, stained glass, quartz, stone, planks, wool, brick, terracotta, prismarine, sea lanterns and more). It **rejects rather than silently substitutes** unsupported blocks, tile entities, entities, directional variants, gravity blocks, liquids, machine state, etc. `usb_import_report.txt` lists unspecified blocks. Hatch orientation, stairs, complex multi-blocks and NBT restoration need separate placement adapters and live tests. The builder is not a command-block or world-editor bypass.
- Advanced users can explicitly map a tested downward-placeable, rotation-invariant mod block in `usb_mapping.txt` using one line per state:
  `mod:block@META mod:item ITEM_META mod:expected_block BLOCK_META STACK_LIMIT VERIFIED`.
  Only use this for a verified placement model; a mismatch stops the worker. Mapping does not grant the ability to configure machines or restore TileEntity NBT.
- 650 KB per compressed input/compact plan, 64 MB decompression bound, 32 million block-volume limit, world height limit, available ComputerCraft disk space and fuel capacity. Very large/highly varied projects must be split into smaller schematics. The offline Python converter is optional; it emits exact counts and unsupported reports:
  `python convert.py input.schematic output.usb`. The host also accepts a raw `.usb` plan. Python `--skip-unsupported` is explicit partial conversion, never a full-build guarantee.
- Live performance depends on loaded chunks, inventory API availability, physical block placement, GPS and route geometry. No unlimited flight, speed modification, or automatic forced chunk loading.

## Local validation

`tests/test_fleet.lua` exercises the real host and worker entry points in a physical mock world: exact placements, transfer verification, task/flight leases, two workers/two docks and 64 workers/16 docks, restarts during calibration, pickup, placement and host flight. The example pavilion is built exactly with two workers; the 64-worker test covers 64 separate strips. `tests/test_import.lua` compares the GZIP/NBT importer to the independent Python converter and validates rotation/material limits, including a separate optional Eclipse Luna file. Live Minecraft testing is still necessary.

Primary API references: [Schematica Alpha format](https://github.com/Lunatrius/Schematica/blob/master/src/main/java/com/github/lunatrius/schematica/world/schematic/SchematicAlpha.java), [Plethora 1.12.2](https://github.com/SquidDev-CC/plethora/tree/v1.12.2-1.2.3), [Computronics Chat Box source](https://github.com/Vexatos/Computronics/blob/master/src/main/java/pl/asie/computronics/tile/TileChatBox.java).
