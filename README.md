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

## Optional: automatic four-computer GPS setup

Before setting up the builder, place four dedicated computers with Ender Modems in the same dimension. Default layout (relative to GPS 1): GPS 2 at X+12, GPS 3 at Z+12, GPS 4 at Y+60. Use actual block coordinates and keep all four chunks loaded. The offsets can be changed, including negative values.

On GPS 1 (not the construction host):

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/gps_setup.lua master
```

Enter the first computer's XYZ once, accept or edit the three offsets, verify the displayed coordinates, and type YES. Keep the master setup open and note its ComputerCraft ID. On each of the other three GPS computers enter:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/gps_setup.lua
```

Choose JOIN (2), enter the GPS 1 computer ID, then its role (2, 3 or 4). Verify the automatically calculated position against the actual computer block and type YES. The setup cannot independently determine physical placement before a GPS network is running. It creates a GPS startup script and backs up any old startup. The master begins GPS hosting after all three registrations; if pairing was interrupted, complete setup or reboot the configured hosts. Test `gps locate` on a separate Turtle at a known position before construction. Never use another dimension's coordinates. Rednet pairing is not encrypted; verify the shown coordinates.

## 1. Choose your installation

### A. New installation — any player

On the new construction host:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_new.lua
```

This launches the guided setup. Click **START SETUP** or press S. Enter:
1. Every worker's own ComputerCraft ID (run `id` on each Turtle). Enter individual IDs, consecutive ranges such as `1-64`, or a mix separated by spaces. Do not include the host, GPS stations or Pocket ID.
2. First park XYZ and number of columns. Parks are a two-block-spaced grid, with two-block spacing on X and Z.
3. Number of loading chests (1–16), each exact wired peripheral name and actual chest XYZ (not the Turtle position one block above).
4. Optional preview computer ID and resource inventories. Use `peripherals` to identify peripheral names.
5. Verify the printed ID/park assignments and confirm YES. Put each worker at its exact assigned park.

**Quick Crystal Chest row setup:** At the loading chests prompt, enter a consecutive peripheral suffix range such as `100-115` instead of a count. Then enter the first and last CHEST block XYZ. The host checks all 16 connected `minecraft:ironchest_crystal_*` names, interpolates the adjacent positions in either direction, and shows the mapping for confirmation. The physical ID order must match the direction you enter. Mixed or nonconsecutive rows still use individual entries. Use the actual chest block Y, not the Turtle standing above it.

**Automatic parking for an already placed fleet:** enter the first corner XYZ, then type `AUTO` at the parking columns prompt and enter the opposite corner XYZ. The filled rectangle must contain exactly the number of registered IDs at the same Y, with no gaps. Workers can stand in any ID order. Their actual GPS position is matched to an unused reserved slot during their first registration; they do not move themselves to a guessed location. Do not place parks directly above loading chests. Keep the vertical flight columns clear. If a new setup was saved but no workers registered or project confirmed, `usb_host parkauto` lets you correct the two corners without deleting state.

#### Register many workers quickly

Enter worker IDs in the New Setup worker ID field:

| Input | Meaning |
| --- | --- |
| `1 2 3` | 3 Turtles, with IDs 1, 2 and 3. Each ID is entered separately. |
| `1-3` | The same 3 Turtles: every ID from 1 to 3, inclusive. |
| `1-64` | 64 Turtles: every ID from 1 to 64, inclusive. |
| `1 64` | Only 2 Turtles: ID 1 and ID 64. |

**Spaces separate individual IDs. A hyphen includes every ID between the first and last number.** Only use a range if all IDs in it belong to building Turtles. Verify the printed IDs and assigned parks before confirming setup.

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

### Ignore an exact material in the current project

With the host dashboard stopped (Q), use:
```text
usb_host skip minecraft:leaves@0
usb_host skip status
usb_host rollout on
usb_host run
```
The example omits Oak Leaves only, not other leaf metadata values. The selected project's original task IDs and world blocks remain intact, but ignored placements are counted as intentionally omitted when progressing through the plan. Unassigned ignored-only tasks need no flight. An updated worker that is still at its park may replace its old loading manifest; any previously staged cargo is safely archived. Loaded workers retain their cargo and skip the specified future placements. A previously opened repair cell is still restored. If a navigation worker is already parked with a saved job, central rollout can install the new ignore-capable worker without clearing its checkpoint. Older parked worker versions can use the optional `usb_skip_worker_update.lua` installer. It also accepts a saved STAGE job before loading, when the Turtle is at its exact assigned park with an empty inventory and zero placement cursor. Ignore settings apply only to this selected project; do not assume previously omitted blocks will be placed by changing a material list later.

### Short local build paths and prioritized DEPOT

Updated workers find a short safe route at the actual build elevation inside their exclusive X/chunk strip, rather than climbing to the global transit plane between every column. They replan around observed obstructions, optionally verify already-correct blocks from an accessible side, and use the high flight plane only for long-distance journeys or genuine obstacles. The planner never mines a transit obstruction. Repair openings are journaled and closed before a recall; the cursor is preserved for resume. The host pushes DEPOT immediately and workers also poll as a fallback. GPS recovery after reboot uses a journaled one-block probe with a host reservation. A fully enclosed strip or a protected obstruction is reported rather than demolished.

Enable central worker rollout from the stopped host with `usb_host rollout on` and then `usb_host run`. Older workers with unfinished saved jobs switch to the new navigation after completing their current assignment. For a stopped Turtle that has already returned to its exact assigned park with no open repair/flight journal, the optional `wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_nav_worker_update.lua` can upgrade its worker and common library together while preserving its checkpoint and cargo. Run `usb_worker auto` afterwards.

### Parallel reserved flight corridors

The host now allows multiple ordinary flights whose three-dimensional routes do not overlap. This applies to already assigned jobs and older workers without reinstalling them. A paused or restarted host retains the existing reservation; recalled workers release abandoned routes only after reporting their stationary GPS position. Flight reservations include the GPS heading-probe margin and protect local depot rows. Conflicting routes still wait until the crossing clears. This safety mechanism is enabled automatically.

### Optional: synchronized group convoys

Stop the host dashboard with Q, then enable synchronized waves:
```text
usb_host group on
usb_host rollout on
usb_host run
```
Existing unfinished jobs resume with their original routes and checkpoints. New waves reserve up to one task per worker, with disjoint build strips inside one 5×5 chunk region. Loaded workers vacate their docks and wait at their own parks, so every loading dock can serve several workers. When all members are loaded they face the departure direction at their own parks and rise together in staggered rows. The leading row flies at the base convoy height, every following row one block higher. The return formation ranks rows in the return direction. Rows travel together along X and Z and safely separate at the destination before building. All members finish their assigned work before reassembling for the group return. Short approach/separation routes use each row's own altitude when clear, reserving their complete 3D paths; conflicting routes fall back to the shared lower cruise plane. No unassigned or empty workers fly. Group travel needs one block of clearance above the normal cruise plane; when the available world height cannot hold all staggered rows, it uses the original flat formation. During a reboot, the convoy holds only for the required GPS heading recovery; checkpoints preserve its exact current leg. DEPOT cancels the current wave and recalls unfinished jobs safely; after resuming those jobs, the next wave uses group mode again. Disable using `usb_host group off` once the current wave is complete.

### Optional: discard verified surplus returns

With a wired Railcraft Void Chest, stop the host dashboard with Q and run:
```text
usb_host void railcraft:chest_void_123 YES
usb_host rollout on
usb_host run
```
Replace the example peripheral with the actual connected Void Chest name. Disposal is off by default. Only newly returned planned material reported by an updated Turtle is eligible, and only after every other task requiring that material is complete. Existing loading-chest contents, ordinary resource chests, fuel, and unrecognized salvage are not destroyed. A missing or full Void Chest does not prevent the worker returning to its park. Never externally deposit or extract from a reserved return dock; its inventory is snapshotted for the transfer. Disable disposal with `usb_host void off` after exiting the dashboard. Use `usb_host void status` to see the configured destination. Existing workers update when idle and parked; active jobs and their checkpoints are preserved.

### B. Existing Eclipse Luna fleet (configuration import)

The following is an illustrative 64-worker, 16-dock installation. **Do not copy these example IDs unless they actually match your own computers.** The importer reads your real existing configuration automatically.

| Example ID(s) | Device | Description |
| --- | --- | --- |
| `2000` | Host | The central construction computer, containing the saved Eclipse configuration. Use this host ID when registering workers and connecting the preview. |
| `2001` | Worker | The first original Turtle's individual ID. |
| `2002-2008` | Workers | Seven additional original Turtles. Each number identifies one Turtle. |
| `2009-2025` | Workers | Seventeen more Turtles, for a total of 25. |
| `2026-2064` | Workers | Thirty-nine additional Turtles, bringing the total to 64. |
| `2065` | Pocket / preview | The Advanced Ender Pocket Computer. This is not a building worker; its own ID is authorized for the preview. |

For example, on Turtle `2001` or Turtle `2064`, the worker installer still receives **2000** because the argument is the host it contacts. The program identifies each worker from its own ComputerCraft ID automatically. On Pocket `2065`, run `usb_preview 2000`. Use `usb_host preview 2065` on the host if the preview ID was not imported. If using Overlay Glasses on a Neural Interface with a different ID, authorize that device's actual ID instead.

The importer reads the existing 64 worker IDs and 16 docks, regardless of their actual computer IDs. An existing paired Pocket ID is imported if present. The original preconfigured profile remains recognized, but its IDs are not required for other installations. For a fresh setup, enter `2001-2064` as an example of a consecutive 64-worker range.

It reads the actual saved Eclipse park assignments, dock names and coordinates, and registered resource inventories directly from the selected host's Eclipse Group checkpoint. It does not guess the ID-to-park order and does not change the old checkpoint.

**Only switch after all 64 Turtles are back at their parks, Eclipse is paused, its dock/return leases are finished, and all worker inventories are empty.** If the importer refuses, do not delete the Eclipse state or bypass its checks. Stop all running Eclipse programs including automatic startup loops before starting the new builder.

On your existing **host** (example: ID 2000), not a Turtle:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_eclipse.lua
```

To explicitly switch the host startup to the new builder and preserve the original startup as a backup:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/install_eclipse.lua SWITCH
```

If setup already exists, use the existing USB programs; do not re-import. The old Eclipse programs and checkpoints remain on disk. A separate `usb_*` checkpoint namespace is used.

**Optional legacy cleanup on dedicated construction Turtles:** stop the old Eclipse program, then run:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/cleanup_legacy.lua
```

This deletes only specifically named obsolete Eclipse program files and backs up the old startup before switching. It preserves all saved state, USB programs and unrelated files. Do not run it if you still need the old Eclipse code immediately; it can be reinstalled separately. Continue with the worker installer below.

### 2. Register each Turtle once

Start the host so it can accept registrations:
```text
usb_host run
```

On each new USB worker, while at its assigned park, supply initial fuel (one coal block recommended) and run this one installer command with your actual host ID.

Fresh worker:
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua worker 2000
```

Existing Eclipse worker, after its old program is stopped:
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua worker 2000 SWITCH
```

Replace 2000 with your actual host ID if it differs from this example. The installer stores the original startup as a backup when SWITCH is selected, installs the USB worker, checks GPS and registers the worker, then reboots into the new startup. The old program and checkpoint files remain. This is necessary once because the previous Eclipse updater only understands its own program. Once USB registration is complete, use the **central updater** for all future USB worker updates.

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

Replace the example coordinates with an empty area away from your depot and existing structure. The host rejects a footprint containing a depot or park column and requires clear air above the highest block (cruise up to Y255). **It cannot scan the entire building site for obstructions**, and it never automatically clears or digs existing blocks by default; optional planned-column repair requires explicit confirmation.

### Optional: glasses projection

Equip the Neural Interface, insert Overlay Glasses into its module slot and an Ender Modem into a peripheral slot, then open its Neural Connector terminal. Run `id` there — this ID can differ from the Pocket's ID. On the host, use `usb_host preview YOUR_NEURAL_ID` while paused and idle, then `usb_host run`.

On the Neural Interface computer (or Pocket for coordinate-only text preview):
```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua preview
usb_preview 2000
```

A blue translucent wireframe shows the rotated dimensions and a yellow box identifies the origin. Up to 192 nearby block runs are projected as translucent boxes, not millions of individual textured blocks. The view refreshes while you walk; Q exits and removes the overlay. Confirm GPS alignment while stationary before building. Plethora's eye-positioned Neural Modem and glasses use the same coordinate basis in 1.12.2-1.2.3. An optional second argument applies a manual Y calibration offset if needed. Large previews are bounded for performance and render distance, not a fully textured Schematica printer.

### Optional: coordinates by Minecraft chat

Connect a Computronics Chat Box to the host in the same loaded area. For a new user, set their exact Minecraft username while paused:
```text
usb_host chatowner YourMinecraftName
usb_host run
```

For any other installation, set your own chat owner explicitly. Commands are accepted only from the registered username in Computronics' `chat_message` event. Use normal chat (not a slash-command):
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

Each worker checkpoints its task, cursor, fuel/loading phase, travel reservation and heading probe. Host checkpoints contain task ownership, dock and flight leases, completed batches and placement. If power fails just after a block was placed, the worker verifies that exact block before moving on. Existing correct blocks are accepted if accessible; an unexpected block or uncertain GPS stops that worker by default; optional repair mode is separately confirmed and restricted. On restart use the same files, keep chunks loaded, and restart or resume if needed. Never delete `usb_host_state.*` or `usb_worker_state.*` or change the project bytes mid-build.

The next work region pauses by default so you can load the correct chunks. If you have reliable server-side chunk loading, `usb_host autoalign on` enables automatic progression; optional `off` restores manual confirmation. Loaded/rendered client chunks alone are not proof that the server ticks every Turtle.

## 6. Update all workers centrally

D to drain active batches and return the fleet, wait until paused and clear of all leases, then exit host dashboard to the shell. Update host code by downloading to temporary filenames and replacing only the USB program files after a successful download (preserve all state). For worker updates:
```text
usb_host updateworkers
usb_host run
```

The updater checks file bytes and Lua syntax, updates registered parked workers, and reports INSTALLED / ALREADY / ERROR / OFFLINE. The default USB startup recovers an interrupted two-file update. Already configured workers do not need another setup. A turned-off Turtle cannot be woken by an Ender Modem alone.

## Optional material preparation and repair

- [Dedicated material host (1-4 Crafty Turtles)](MATERIAL-PREP.md): calculate Schematic material requirements, use condenser stock first, craft shortages into shared resource inventories, not into pickup docks.
- [Repair, waterless import and explicit structural mode](REPAIR.md): optional planned-column digging and durable restoration, water exclusion, extended double-slab cost, and precise limits for unsupported blocks. Default building remains non-destructive.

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

### Independent Pocket remote (optional)

An Advanced Ender Pocket Computer can control the host while a separate Neural Interface continues to display the hologram. Use distinct computer IDs, for example Pocket **2065** and Neural Interface **2066**.

If upgrading an existing Universal Schematic Builder host, press **Q** on its dashboard to pause and exit, then run:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_depot_update.lua
usb_host remote 2065
usb_host run
```

This updater verifies the previous release, retains a copy of the old host program, and leaves projects, checkpointed jobs, source inventories, worker programs, and the preview ID unchanged. On a fresh installation with the latest host, skip the updater. Use the actual ID of your Pocket, not the example.

On the Pocket Computer:

```text
wget https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_remote.lua
usb_remote 2000
```

Replace 2000 with the construction host's actual ID. Afterwards `usb_remote` remembers the host. The display refreshes every second, with progress, worker status, loading dock usage, and the current region. Click the buttons or use **S** (start/resume), **P** (pause), **D** (depot), **N** (next worker page), **Q** (exit the remote only).

DEPOT requests a checkpointed return to each assigned park. Updated workers finish a safe movement or close any temporary repair openings, preserve their unfinished task and cargo, and resume the same cursor on START. Legacy workers drain their assigned tasks before parking. Start retains the host's confirmed-placement and online-worker checks. A command acknowledgement confirms acceptance, not physical completion. A lost acknowledgement is not automatically retried. Remote authorization is stored independently from the preview; use `usb_host remote off` while paused to revoke it. ComputerCraft Rednet ID filtering is not cryptographic authentication; operate on a trusted network.

### Short depot routes and rolling updates

For an aligned depot (one dock per distinct row, all parks aligned on those rows and clear of the construction footprint), park-to-dock and dock-to-park traffic flies only two blocks above the highest depot position. Up to 16 chests may be leased and loaded in parallel. Adjacent short-flight rows are staggered to protect the GPS heading probe, including after a restart. Long trips to the building still use the building's safe cruise height. An unaligned depot falls back to the original high route. Keep the low flight corridor clear of obstacles.

To upgrade an existing host, exit with **Q**, then run:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_depot_update.lua
usb_host rollout on
usb_host run
```

The host verifies and replaces only its program; all saved projects, jobs, docks, parks, source inventories, remote and preview settings stay intact. Idle parked workers download the verified worker release wirelessly (their normal USB startup is required); assigned legacy workers finish their current task before updating. This avoids resetting active work. Newly updated workers immediately use aligned depot routes for new batches. The rollout turns itself off after all workers report the new capabilities. Do not remove any checkpoint or manually move a worker during an active flight.

### Host network stability update

On a host already running the short-depot release, press **Q**, then run:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_network_update.lua
usb_host run
```

If returning the fleet, press **D** again after restarting the host. This update changes only the host program; it preserves all projects, active jobs, and worker checkpoints. No worker or Pocket reinstall is necessary. A separate bounded network inbox receives requests while material operations yield, coalesces worker retries, and prioritizes control commands. Loading is processed in small verified increments. A recently silent worker is shown as LINK DELAY before OFFLINE; START still requires a recent valid report. Keep the host, GPS stations, and worker chunks server-loaded. The update cannot wake a powered-off or unloaded Turtle.

### Add supplies during a paused build

Press Q to pause and exit the host, then register an additional material source even if unfinished jobs are checkpointed:

```text
usb_host condenser projecte:condenser_123 minecraft:coal_block@0
usb_host run
```

Use the actual peripheral name. For MK1 the specified target must match slot 1; that slot is never removed. Existing tasks, flight and dock leases are retained. The host must be stopped before changing source rules.

### Immediate checkpointed recall in flight

An updated worker can divert an active long-distance flight to its original park at the next safe motion boundary (control polling may take a few seconds). The existing flight nonce and exclusive reservation are redirected, not deleted. Short depot hops finish their protected local row; open repair cells and heading probes must be restored before recall. The route still uses the safe long-distance cruise level when required. An offline worker cannot receive DEPOT.

For an existing host, press Q, then:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_recall_update.lua
usb_host rollout on
usb_host run
```

Parked **idle** workers update centrally; older assigned workers still follow their installed code until they finish their current job. For an individual old worker that cannot finish or return, stop its program normally, then use `wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_worker_recall_update.lua` followed by `usb_worker auto`. That installer preserves the current job and position checkpoint and refuses an unknown worker version or an interrupted central update. Never delete worker state or manually move a leased Turtle. The host must also run the recall version.

### Repairing an old loading route

For a parked worker with an old saved loading job and no depot Y, install the route update on the host and that worker. The worker refreshes the dock reservation before moving. Staged materials remain in storage, and the task and cursor are preserved. If the assigned row is busy, the worker waits at its park; no high detour is used.

### Exact loading and automatic surplus recovery

With all workers parked, exit the host dashboard, install `usb_pickup_update.lua`, run `usb_host rollout on`, then `usb_host run`. Wait for the worker rollout to complete before START. Every pickup is bounded by the missing quantity of its individual item key. Excess cargo is returned to its reserved loading chest and preserved; the host stages the exact remaining items. Items are never voided by this recovery. If a legacy worker is stuck at its assigned chest in PICKUP, stop its program and use `usb_pickup_worker_update.lua` on that stationary worker, then resume it.

### Resuming a recalled convoy

After DEPOT, wait for every worker to reach its assigned park. START re-forms the group from saved unfinished tasks and adds idle workers with non-overlapping work in the same 5x5 region. Loaded workers retain their cargo and resume at the next uncompleted block; completed workers return cargo locally without flying back to the build.

### Staggered convoy update

For an existing installation, use DEPOT, wait for all workers to park, then press Q on the host. Run:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_tier_update.lua
usb_host rollout on
usb_host run
```

Wait for all workers to update before START. Existing jobs, cargo and completed blocks are preserved. No new parking positions or chest configuration are required.
