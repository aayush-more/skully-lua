# Vehicle Collector

**v0.3.0 · Five-model trial · GTA V Enhanced · Cherax Premium**

Collect one vehicle at a time and resume where you left off. This script maintains a local checklist, requests Cherax's personal-vehicle conversion, and waits for you to verify that the vehicle was saved.

The included models are **Truffade Adder**, **Overflod Autarch**, **Bravado Banshee**, **Vapid Bullet**, and **Grotti Cheetah**. Previews are static images that change with the queue.

## What this build supports

| Included | Requires manual action |
| --- | --- |
| Spawn and seat the local player in the next vehicle | Choose a compatible, empty garage slot |
| Request the exact, uniquely matched conversion button | Check actual garage ownership |
| Persistent queue, ownership records, and unresolved attempts | Confirm Saved or Confirm Not Saved |
| Skip to end, Already Owned, and requeue deleted vehicles | Keep the checklist consistent with your garages |
| Two checksummed state snapshots and recovery review | Review garage contents after recovering a snapshot |
| Optional previews, reload control, and diagnostic report | Download preview images once |

This repository contains a refinement of the original v0.2 trial. The separately discussed v1.0 beta package is **not included here**. Four profiles, configurable garage capacity, bulk ownership import, and an expandable catalog are not implemented in this build. The old fixed “Capacity: 60” label has been removed because the script cannot measure available garage space.

## Installation

1. Stop `VehicleCollector_Test.lua`, `VehicleCollector_Test_2.lua`, and any other running copy of the collector.
2. Open your actual Cherax `Lua` folder. It contains `Documentation.json`; its location depends on your Documents/OneDrive setup. An example is `%USERPROFILE%\OneDrive\Documents\Cherax\Lua`.
3. Copy the **contents** of this package into that folder. Replace the script and guides when upgrading; preserve your saved data.
4. For optional images, double-click `DownloadPreviewImages.cmd`. It uses Windows `curl.exe`, needs an internet connection, and does not require administrator permissions. Existing PNGs are replaced only after their downloads succeed.
5. Refresh files in Cherax and run **`VehicleCollector_v1.lua`**.
6. Open the **Vehicle Collector** tab. Click **Scan features / export report** before the first attempt.

Expected layout after installing and downloading images:

```text
Cherax/
  Lua/
    Documentation.json
    VehicleCollector_v1.lua
    DownloadPreviewImages.cmd
    README.md
    README.txt
    VehicleCollectorImages/
      adder.png
      autarch.png
      banshee.png
      bullet.png
      cheetah.png
```

The filename `VehicleCollector_v1.lua` is retained for continuity with the existing folder. The release version shown in the script is **0.3.0**. Run only one collector at a time; instances share the same state files. This build has one collection record, so use it for one character's collection.

Preview lookup also supports `Cherax/Lua/VehicleCollector/VehicleCollectorImages/` and the older `Cherax/VehicleCollectorImages/` layout. The flat Lua-folder installation above is recommended for script discovery.

## Collecting a vehicle

1. Enter a playable session and make sure an empty, compatible garage slot is available.
2. Click **Collect Next Vehicle** once. The collector records an unresolved attempt in both snapshots before spawning anything.
3. It spawns the model, seats you, checks the model and driver seat of that exact vehicle, then requests conversion.
4. In Cherax's conversion flow, select an **empty** garage slot yourself.
5. Check the garage. Click **Confirm Saved (verified in garage)** only if the vehicle is actually owned. This advances the queue and saves the updated record.
6. If you verified that it was not saved, click **Confirm Not Saved (verified absent)**. The model stays first in the queue for a later retry.

If you are unsure, leave the attempt unresolved. Restarting restores it and prevents another collection attempt until you resolve it. A successful spawn, callback, or message alone does not establish permanent ownership. Verify persistence after leaving and rejoining the game during live testing.

## Queue and ownership controls

| Control | Result |
| --- | --- |
| **Skip to End** | Moves the next vehicle to the back and saves the order |
| **Already Owned** | Asks for confirmation, then records the next model as owned without spawning it |
| **Requeue [vehicle]** | Asks for confirmation, removes its local owned record, and adds it to the end |
| **Reset local progress** | Asks for confirmation, saves a pre-reset snapshot, then restores the five-model queue |
| **Reload previews** | Releases cached images and retries loading them on the next frame |
| **Scan features / export report** | Checks conversion-button availability and writes a diagnostic report |

For a vehicle you deleted from your garage, use **Requeue [vehicle]**. If you deleted all previously collected cars, use **Reset local progress** after resolving any pending attempt. Resetting changes only the checklist; it does not remove in-game vehicles. Each confirmed reset replaces the previous pre-reset snapshot, so copy it elsewhere first if you want to retain an older one.

The collector never selects a garage or slot. Skip, Already Owned, requeue, and reset are unavailable while an attempt is unresolved. Automatic duplicate prevention applies only to this local checklist; it cannot detect vehicles you obtained elsewhere.

## Saved data and upgrading

Data is stored in the **Cherax menu root**, as returned by `FileMgr.GetMenuRootPath()`, not beside the Lua script. The tab displays the exact state and report paths.

| File in the menu root | Purpose |
| --- | --- |
| `VehicleCollector_state.txt` | Current `VC2` snapshot with revision and checksum |
| `VehicleCollector_state.backup.txt` | Second snapshot of the latest successful save |
| `VehicleCollector_before_reset.txt` | State immediately before the last confirmed reset |
| `VehicleCollector_Test_state.txt` | Original `VC1` trial state, read only during first migration |
| `VehicleCollector_report.txt` | Most recent feature scan; replaced by each scan |
| `VehicleCollector_log.txt` | Appended action/error messages; separate from the scan report |

Every queue or ownership change is saved immediately. A collection attempt is written and read back from both state files before spawning. If a write or verification fails, collection pauses until you stop and reload the script. No state is saved on unload, so stopping the script cannot overwrite a newer snapshot with stale memory.

For an update, stop the collector, back up these data files, replace the package files, and run the updated script. Do not delete either state file to update or reset. Do not run older prototypes against the same collection.

### Importing an older trial

When both new state files are absent, the script imports a valid `VehicleCollector_Test_state.txt`, preserving queue order, owned vehicles, and pending attempts. It leaves that old file unchanged. Malformed legacy state pauses the collector instead of starting over.

After migration, the new snapshots take precedence. If you have since removed cars from the game, reconcile them with **Requeue** or **Reset local progress**. This avoids silently discarding someone else's existing progress during an upgrade.

### Recovery

- **Both snapshots valid:** the latest revision is loaded. A crash between writes can leave different revisions; the newer valid one is used, including any unresolved attempt.
- **One snapshot valid:** collection pauses. Review all five models in your garage, choose **Review recovery**, and confirm the review. Then reconcile the restored list with Already Owned/requeue and resolve any pending attempt before collecting.
- **Both snapshots invalid or equally numbered but conflicting:** collection stays paused. Existing files are preserved; the script does not silently restart or fall back to old trial progress.

If neither snapshot is usable, stop the script and make copies of the damaged files. Restore the **same known-good VC2 snapshot** to both `VehicleCollector_state.txt` and `VehicleCollector_state.backup.txt`, then reload. A saved `VehicleCollector_before_reset.txt` can be used this way, but may be older than your latest garage changes. Review all five vehicles after any manual restore. Do not edit checksummed data by hand.

These snapshots detect malformed or incomplete saves and retain a second copy; they are not a substitute for external backups. If all saved data is removed, the script cannot reconstruct previous ownership from the game.

## Troubleshooting

| Symptom | Next step |
| --- | --- |
| Conversion button missing or ambiguous | Run Scan features and inspect the report. Confirm your Cherax build/tier exposes **Convert Current Vehicle To PV**. The script intentionally refuses to guess between matches. |
| No vehicle spawned | Check the status text, conversion scan, and local player/session. A failed preflight does not create a new attempt. |
| Spawn or seating failed | The attempt remains unresolved. Check your garage before using Confirm Not Saved, then retry when ready. |
| Conversion ran but no vehicle is owned | Confirm Not Saved only after checking. Automatic garage selection and ownership verification are not implemented. |
| Preview missing | Run the downloader in your Lua folder, check for the five PNGs, then click Reload previews. Collection works without images. |
| Preview still fails | Check `VehicleCollector_log.txt` for a preview error. Texture/rendering compatibility needs a live Cherax check. |
| State save failed | Keep the state files, check folder permissions and available disk space, then stop and reload the script. |
| Progress differs from the garage | Use Already Owned or Requeue after verifying the vehicle; do not treat the local count as free garage space. |
| Old “Vehicle Collector Test” tab remains | Stop the old prototype. Run only `VehicleCollector_v1.lua`. |

For troubleshooting, provide the displayed script version, Cherax/game version, exact error, and the feature report. Review paths and collection information before sharing a report or log.

## Testing and compatibility

The earlier trial targeted Cherax 5.53.1 / GTA V Enhanced. This refinement uses that script's API surface, checked against the local exported Cherax documentation. The offline regression suite simulates persistence, failures, queue controls, native calls, and preview rendering.

**Live validation remains required:** menu layout, image rendering, conversion-button behavior, seating, and actual garage persistence. Mock tests cannot prove those behaviors. Static PNG previews are implemented; Cherax's rotating native vehicle preview is not used.

## Distribution and image credits

Use the repository's `scripts/build_package.py` with Python 3 to create a clean ZIP, or share only the Lua script, downloader, and the two guides. Do not include your state files, logs, feature reports, or historical test scripts. Each recipient creates their own local progress on first launch.

The optional downloader fetches previews from [MericcaN41/gta5carimages](https://github.com/MericcaN41/gta5carimages). Those images are not bundled in the release ZIP. Installation and offline collection tracking work without the downloader; internet access is needed only to fetch previews.
