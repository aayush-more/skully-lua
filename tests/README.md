# Vehicle Collector regression tests

Run from the repository root with Lua 5.4:

```powershell
lua tests/vehicle_collector_spec.lua
```

The tests load the actual installable script in a fresh Lua environment per case. Cherax APIs, the job queue, native calls, ImGui, textures, and saved files are simulated. They never run the installed game script, access real garage data, or write to your Cherax installation.

If Lua is unavailable, Python with `lupa==2.6` provides a Lua 5.4 runtime. Install it in a virtual environment of your choice, then run:

```powershell
python -c "from lupa.lua54 import LuaRuntime; from pathlib import Path; LuaRuntime().execute(Path('tests/vehicle_collector_spec.lua').read_text())"
```

## Coverage

- Fresh start, skip order, saved ownership, completion, and restart persistence.
- Pending attempts, unavailable conversion features, duplicate button matches, and localized labels.
- Invalid legacy state, migration, checksums, partial saves, recovery review, and failed read-back.
- Confirm/cancel flows for existing ownership, requeue, and reset with a pre-reset snapshot.
- Wrong vehicle/model, unavailable player, spawn/conversion errors, and unload during queued work.
- Job locking, scheduler/logger errors, missing/broken previews, reloading, and texture cleanup.
- Separate diagnostic reports and event logs.

## Live verification before publishing beyond the trial

Use a copy of your saved data and run only the current collector:

1. Install using the documented flat folder layout; confirm the correct tab and all controls appear.
2. Run the preview downloader and confirm each of the five images displays after skipping/reloading.
3. Scan features and verify exactly one conversion button is found.
4. Collect one model into an empty slot; confirm that seating and conversion target that vehicle.
5. Check ownership in the garage, confirm saved, restart the script, and verify the next vehicle and count.
6. Leave an attempt unresolved, restart, and verify further collection remains unavailable.
7. Verify the vehicle still exists after leaving and rejoining GTA.
8. Test Already Owned, requeue after removing a vehicle, and reset/cancel while checking the local record.

Mock tests establish script behavior under the simulated API contract. They do not verify Cherax rendering, live native behavior, garage compatibility, or permanent ownership.
