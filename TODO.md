# To do

## Later

- [ ] **Full graphics overhaul.** The MVP is deliberately greybox: plain parts, no meshes, art or animations. Replace with a real visual pass:
  - Map: proper night-market stalls, canopies, ground textures, props, lighting and post-processing (bloom, colour correction).
  - Items: real models for all 30 items instead of the block placeholders.
  - Characters: carry pose/animation while holding a stolen item, guard pet model and animations.
  - UI: real icons instead of emoji, polished panels and crate opening effects.
  - Sounds: fill in the ids in `src/shared/Config/Sounds.luau`.
  - The map is built in code by `MapService`, but a hand-built map with the same part names and tags replaces it automatically (see `MapService.init`).
