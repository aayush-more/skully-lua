Vehicle Collector v0.3.0 - quick start
====================================

Five-model trial: Adder, Autarch, Banshee, Bullet, Cheetah.
Requires Cherax Premium with Convert Current Vehicle To PV available.
Read README.md for the complete install, upgrade, recovery, and troubleshooting guide.

INSTALL
1. Stop older collector scripts. Run only one collector at a time.
2. Copy this package's CONTENTS into your Cherax Lua folder, beside Documentation.json.
3. Optional: run DownloadPreviewImages.cmd. It uses Windows curl.exe; no admin needed.
4. Refresh Files in Cherax and run VehicleCollector_v1.lua.
5. Open Vehicle Collector and click Scan features / export report.

USE
Collect Next Vehicle -> manually choose an EMPTY garage slot -> check ownership
-> Confirm Saved, or Confirm Not Saved only after verifying the vehicle is absent.
The script never selects a garage or confirms ownership automatically.

PROGRESS
Queue order, owned records, and unresolved attempts resume after restart.
Two checksummed snapshots live in the Cherax menu root; the tab shows the path.
Do not delete saved data when upgrading. A valid older trial state is imported
automatically only when both new snapshots are absent; the old file is preserved.

DELETED CARS
Use Requeue [vehicle] after removing a car from your garage.
Use Reset local progress if you removed all of them. It asks for confirmation
and saves VehicleCollector_before_reset.txt first. In-game vehicles are unchanged.
Resolve pending attempts before resetting or editing the checklist.

PREVIEWS
If images are missing, run the downloader and click Reload previews.
Images are optional; collection controls still work without them.
Source: https://github.com/MericcaN41/gta5carimages

RECOVERY
If only one snapshot is valid, review all five models in your garage before
confirming recovery. Reconcile the list before collecting again.
If saving fails, keep both files and stop/reload after fixing file permissions.
If no valid snapshot remains, follow README.md; do not delete files to start over.

SHARING
Share a clean release ZIP, not personal state, reports, or logs.
This build is the five-model trial, not the separately discussed v1.0 beta.
Profiles, a full catalog, and live garage inventory are not implemented.
Live Cherax behavior and actual ownership persistence still need in-game testing.
