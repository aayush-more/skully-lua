# Cherax Lua Scripts

Small, focused Lua tools for Cherax. Current development is on **Vehicle Collector v0.3.0**, a five-model trial for GTA V Enhanced.

## Vehicle Collector

Work through a vehicle queue one car at a time, with an optional image preview and saved progress. The collector spawns the next model, seats you in it, and requests Cherax's **Convert Current Vehicle To PV** action. You select an empty garage slot and confirm ownership after checking your garage.

- Resume the same queue after restarting, including unresolved attempts.
- Skip a vehicle to the end, mark an existing vehicle owned, or requeue one you deleted.
- Save progress to two verified, checksummed snapshots.
- Reset local progress with confirmation and a pre-reset backup.
- Export a feature report for troubleshooting.

**Requirements:** Cherax Premium with the conversion feature available, GTA V Enhanced, and an empty compatible garage slot for each vehicle you save. This build includes Adder, Autarch, Banshee, Bullet, and Cheetah. It does not scan your garages or collect the full vehicle catalog.

### Install and use

1. Stop any older Vehicle Collector script.
2. Copy the **contents** of `VehicleCollector/` into your Cherax `Lua` folder.
3. Optionally run `DownloadPreviewImages.cmd` to install the five previews.
4. Refresh Cherax's Lua files and run `VehicleCollector_v1.lua`.
5. Open **Vehicle Collector**, scan features, and collect one vehicle at a time.

Read the [complete guide](VehicleCollector/README.md) for the folder layout, upgrading, deleted vehicles, recovery, and troubleshooting. The script filename is retained from the existing package; its displayed release version is **0.3.0**.

## Repository layout

| Path | Purpose |
| --- | --- |
| `VehicleCollector/` | Current installable script, optional preview downloader, and user guides |
| `lua-test-scripts/` | Historical in-game prototypes; do not run alongside the current collector |
| `tests/` | Offline regression tests with a simulated Cherax environment |
| `scripts/build_package.py` | Builds a clean ZIP containing only the distributable files |

## Validation

From the repository root, run the offline suite with Lua 5.4:

```powershell
lua tests/vehicle_collector_spec.lua
```

The suite covers restart persistence, interrupted attempts, state corruption, failed writes, legacy import, queue controls, conversion checks, and previews. It never connects to GTA or writes real collector data. See [test notes](tests/README.md) for an alternative Python runner and the live verification checklist.

In-game rendering, conversion behavior, and permanent ownership still require a live Cherax check. A successful conversion callback is never treated as proof of ownership.

## Share a clean build

```powershell
python scripts/build_package.py
```

This requires Python 3 and creates `dist/VehicleCollector-0.3.0.zip` with an explicit file list. Personal state, logs, test scripts, and downloaded images are excluded. Share that ZIP rather than your installed Cherax folder. Preview images are fetched separately from [MericcaN41/gta5carimages](https://github.com/MericcaN41/gta5carimages).
