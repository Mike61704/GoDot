# Texture provenance audit

Verified 2026-11-18 by downloading the source page and its linked archive.

Source: [https://opengameart.org/content/16x16-block-texture-set](https://opengameart.org/content/16x16-block-texture-set) by ARoachIFoundOnMyPillow.
The page lists **CC0 1.0 Universal** and links https://creativecommons.org/publicdomain/zero/1.0/.
Archive: https://opengameart.org/sites/default/files/blocks_2.zip
Archive SHA-256: `49560e2697cebd7019fec7fd9368120715fd796c88b66e403da3e870c4afa467`.

Matches below compare decoded RGBA pixels, so PNG encoding differences do not affect attribution.

| Local file | Source URL | Archive member | License | SHA-256 | Unique RGBA colors |
| --- | --- | --- | --- | --- | --- |
| dirt.png | https://opengameart.org/content/16x16-block-texture-set | blocks/dirt.png | CC0 1.0 Universal | `0f4d8f70702e410157e670e0e5f63bc06aa624a1c312e8a0c8ff69eaa5499292` | 5 |
| grass_top.png | https://opengameart.org/content/16x16-block-texture-set | blocks/grass_top.png | CC0 1.0 Universal | `dce0f22011225ddd2b0b86f223c5699c020c681379b9e0ecc2be948a5e5dba79` | 4 |
| leaves.png | https://opengameart.org/content/16x16-block-texture-set | blocks/oak_leaves.png | CC0 1.0 Universal | `5f0acdfb8a9fcb1f2c33496a6b9357f306bf6954087379caa2506afd76726ad3` | 5 |
| log.png | https://opengameart.org/content/16x16-block-texture-set | blocks/oak_log_side.png | CC0 1.0 Universal | `e0aad292a8401a2c3f070539953c2bcce8c67b7d01dff943fbceec387aa5fb09` | 4 |
| sand.png | https://opengameart.org/content/16x16-block-texture-set | blocks/sand_ugly_2.png | CC0 1.0 Universal | `42536b97603b2ed9742f76759cf3a70a55f0074076fa77d8081c211f09d3a155` | 4 |
| stone.png | https://opengameart.org/content/16x16-block-texture-set | blocks/stone_generic.png | CC0 1.0 Universal | `96d7bb177855d7b1157c559d75ac28fb626add4f20850b93c0d0304e0545faf7` | 5 |
| water.png | UNVERIFIED | No matching archive member | Unknown; do not redistribute as CC0 | `ef9227696891dfeff86056292833b6bce9f0764c14b7424bce9cce137959c0bd` | 4 |

## Blockers

The staged water.png does not match any image in the archive; this pack contains no water texture. Its license cannot be inferred from the other files.

All individual source images have at most 10 unique RGBA colors. The pack uses the Comfy52 palette. None can meet the mission requirement of at least 60 unique colors per tile unmodified. Downloading replacements from the same pack does not resolve this constraint. Upscaling with nearest sampling also does not add colors.

The six verified tiles remain untracked along with the unverified water tile pending resolution. This audit does not authorize or claim a license for water.png.
