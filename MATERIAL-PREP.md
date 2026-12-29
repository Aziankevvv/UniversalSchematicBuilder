# Dedicated material preparation (1–4 Crafty Turtles)

The builder's flying workers do not craft. A **separate material host** uses the verified CC-ME crafting engine to prepare only missing materials from a schematic or an inert material manifest. The existing CC-ME installation is not changed. The material host supports one to four dedicated Crafty Turtles and direct wired inventories only; it does not request LP crafting.

## Hardware and shared storage

- One separate computer with an activated **Wired Modem** connected directly to it, and enough free computer disk space (roughly 909 KB for installation, plus configuration and free working space).
- 1–4 Crafty Turtles, each connected to the same wired network using an activated Wired Modem Block; the Crafty upgrade is required. These are stationary recipe workers, not the flying builder Turtles.
- An ordinary dedicated input chest and a distinct ordinary return/output chest; the latter is for unexpected or leftover results only, not the destination of every finished material.
- Resource inventories and enough ordinary intermediate/buffer chests to hold produced materials. Connect the builder host's wired inventory network to these same supplies/buffers and register them as material sources on the builder. **Do not select the builder pickup/loading docks as material-preparation buffers or sources.** Do not share workers with another crafting host.
- Energy Condensers and bulk storage can serve as additional resource sources. Keep them accessible through the wiring, and add EMC via the desired production setup. The script does not add EMC or change their target item.

## 1. Install the crafting workers

Find the separate material host computer's ID with `id`. For an example host ID `2000`, on each Crafty Turtle:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/material_install.lua worker 2000
reboot
```

Substitute the real material host ID, not the builder host ID. If the Turtle has an existing unrelated startup, the installer refuses to overwrite it. Only when intentionally repurposing that Turtle, append `SWITCH` to the installer command; the previous startup is backed up. A worker restart retries its local crafting program after shutdown. The host checks that workers are empty before crafting.

## 2. Install and configure the separate material host

On the dedicated material computer:

```text
wget run https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/material_install.lua host
storage setup
storage workers
```

The installer downloads a pinned release of the original engine and its recipe database and adds the dedicated material-preparation command. It verifies files before storing them, does not overwrite differing existing programs, and limits the host to four workers. Select the input and separate return/output chest, the resource inventories, then the ordinary production buffer bank. Select only your Crafty Turtles. This host keeps produced items in the configured shared intermediate inventory bank rather than a single output chest. Use `storage addstores` or `storage buffersetup` when adding suitable storage later.

### Energy Condensers

Register each condenser as a **resource source only** using the actual target item ID/metadata, for example:

```text
storage condenser projecte:condenser_123 minecraft:snow@0
```

Use the actual peripheral name and exact target. MK1 requires an explicit target and reads matching items only from slots 2–91; its first slot is protected. MK2 reads output slots 43–84. It can also be given an explicit target (recommended, especially while empty). Without an explicit target, MK2 products are inferred only from items currently visible in its output slots. If the condenser target changes, update its registration.

Configured condenser products are **not crafted**, even as intermediate ingredients. Their current available output stock is counted, and shortages appear as `WAIT CONDENSER`. This avoids crafting items that ProjectE is supposed to produce. A recipe requiring a condenser ingredient may have to wait for that ingredient to arrive.

## 3. Calculate and prepare materials

Before using either command, stop building and ensure other crafting or transfer systems are not using the same supplies. `PLAN` is read-only and does not require the workers to be online. For the checked-in example modern building:

```text
storage materials https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/modern-buildingSquared.schematic PLAN
```

Or use a GitHub material manifest / local manifest instead of the schematic:

```text
storage materials https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/modern-buildingSquared.materials.txt PLAN
storage materials materials.txt PLAN
```

The manifest format is plain text, with one exact item and required count per line:

```text
USB-MATERIALS1
minecraft:stone@0 2500
minecraft:stone_slab@0 206000
```

`PLAN` reports current stock quantities, missing quantities, condenser shortages, available recipe stages and unavailable recipes/ingredients. It does not move items or craft. `PREPARE` recalculates from live stock and asks for explicit `YES` before crafting:

```text
storage materials https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/modern-buildingSquared.schematic PREPARE
```

Existing final target stock is reserved before recipe planning, so it cannot be consumed by another planned material. Only shortages that can be supplied by the known recipes are planned. If some requirements are unavailable, the host can prepare the remaining feasible items and reports a partial result. After crafting it reads the shared storage again, prints verified `available/required` quantities, and only says `ALL MATERIALS READY` when every target is present. If a failed or uncertain craft occurs, inspect workers and return/output chest before manually retrying; automatic retries are deliberately avoided. The existing crafting system is limited to real Crafty Turtle recipes. Supply unsupported or machine-only items via stock/condensers or additional manual processing; water is not ordered, and an item count is not a guarantee of build placement support.

The example schematic contains 526,485 required item units. If all of them had to sit in standard 64-item inventory slots, that would mean at least 8,227 slots (roughly 77 empty 108-slot Crystal Chests); existing bulk sources and condensers may avoid much of that buffer requirement. Lack of buffer room stops the crafting scheduler rather than dropping or silently losing materials.

When material stock is ready, register the shared resource and buffer inventories on the builder host and start the build separately. This first preparation release does not automatically start the builder or alter its checkpoints.

## Local verification

The installer patch, actual material CLI, four-worker scheduler, reservation/partial-result logic, direct modern schematic read (52 item types, 526,485 item units), very large count planning, MK1 protected slot/MK2 output-only behavior and condenser-target recipe filtering were exercised in local Lua tests. Minecraft hardware and actual resource availability still need a live test.
