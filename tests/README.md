# Boat and Sea Event regression checks

Run from the repository root with Node.js and npm:

```sh
npm --prefix tests ci --ignore-scripts
npm --prefix tests test
```

The runner parses both complete scripts, then extracts the actual `BoatTravel`
controller, `SeaCombat` factory, and selected Sea Event and Leviathan functions
from `andepzai.lua` and executes them in
Luau Web with mocked Roblox services. It does not connect to Roblox or fire any
real remotes. Compiling the complete monolithic main script with this WASM runner
raises `WebAssembly.Exception` for both the pre-change and changed versions;
the cause is unresolved, so complete main-script compilation is not verified.
The extracted controller and feature functions are compiled and executed here.
The mock suite also checks boolean-map Sea Event selections, crew aliases, the
brigade filter, and the supplied Leviathan stand heights.

Reference material supplied by the user:

- `banana_deobfuscated_v3.luau`: `BoatHelm.Load`, `BoatHelm.Sit`, `BoatHelm.Axes`, `RideBoatOf`.
- `RealKidHub.lua.txt`: `SeaEvent_AutoSeaEventWithFriend` and the server-seat/boat movement branches.

Exact game build is unknown. All new module paths, tags and protocol names are
listed in `BoatTravel.Schema` and resolved against the live client. Missing
server-seat or boat-controller support reports a `[Boat]` status and gates that
operation. Failed module loads retry after five seconds.

Live verification needed on the intended build:

1. Select an existing player's boat and enable Start Multi Leviathan. Confirm
   that it uses a vacant cannon/passenger seat while the host remains at the helm.
2. Enable Auto Find Leviathan as well. With the host driving, Multi must retain
   the passenger seat; a vacant helm may be used for automated searching.
3. Stand up, respawn, despawn the boat, change the host, and toggle the feature
   off during approach. Confirm bounded retries and no late Sit requests.
4. Run Sea Event with a selected owned boat. Verify boat purchase, boarding,
   sailing to the chosen zone, target detection, leaving the seat to fight, and
   boarding again afterward. Verify old boats and boats with `ServerSim = true`.
5. Verify harpoon-seat transfer and heart towing on the intended live build.
   The existing harpoon arguments come from the project; this check does not
   establish that those arguments remain correct on a newer game build.
6. When stopping or unloading, verify that boat-input sampling, collision,
   force settings and owned connections are restored. If a branch fails, send
   its `[Boat]` status and runtime stack from `andepzai/az_scan.txt`.
