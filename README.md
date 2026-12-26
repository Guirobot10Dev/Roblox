# BrickWorks

A Roblox engineering sandbox: snap parts together, run the machine, see why it works. The full design is in [BrickWorks-Plan.md](BrickWorks-Plan.md) and progress is in [STATUS.md](STATUS.md).

## Play it in Studio

1. Download `BrickWorks.rbxl` from this repository.
2. In Roblox Studio choose **File → Open from File** and pick it. It opens as its own place and does not touch anything else you have open.
3. Press **Play**.
4. Open the **Output** window. It should say `[BrickWorks] self-test: 25 passed, 0 failed`.

## Try the editor

1. Press **4** (2×4 plate) and click the middle of the bench.
2. Press **2** (1×2 brick), press **R** to turn it, aim at the plate's studs and click. The strip at the bottom says how many studs it joins before you click.
3. Press **3** (2×4 brick) and aim at the bench so it cuts into the plate. The ghost turns red and the strip says why. Clicking changes nothing.
4. Press **Z** to undo and **Y** to redo.
5. Press **Q** to stop placing, click a piece, then press **X** to delete it.
6. Press **H** for the full control list. It changes to match touch or a controller.

## Work on it

`src/` is the source of truth and Rojo turns it into the place.

| Folder | Holds |
|---|---|
| `src/shared` | Units, rotations, catalog, placement rules, snapping, blueprint format |
| `src/server` | Benches, edit authority, history, rate limits |
| `src/client` | Input, camera, ghost, panels |
| `src/tests` | Tests that run in Studio and on the command line |
| `tools` | Checks, and a stand-in for the engine that runs the built place without Studio |

With [Rokit](https://github.com/rojo-rbx/rokit) installed, run `rokit install`, then `rojo serve` to sync into Studio live. `tools/check.sh` formats, builds and runs every automated test.
