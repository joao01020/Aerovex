# Jacaranda Tree

## Source

- Asset: Jacaranda Tree
- Provider: Poly Haven
- Source: https://polyhaven.com/a/jacaranda_tree
- License: CC0 1.0 Universal
- License information: https://polyhaven.com/license

## Geometry

| Model | Triangles |
|-------|----------:|
| lod0.glb | 15000 |
| lod1.glb | 5000 |
| lod2.glb | 1000 |

## Modifications

- Component-based geometry reduction.
- Spatially distributed face selection.
- Separate levels of detail.
- Shared external textures.
- Binary geometry and texture integrity verification.

## Textures

All three models share nine 1024x1024 textures.

Texture resolution and binary image data were preserved
during texture externalization.

Mipmaps must remain enabled for all textures.

## Runtime configuration

- Near distance: 20 meters.
- Far distance: 50 meters.
- Hysteresis: 5 meters.
- LOD update interval: 0.2 seconds.

These values are initial benchmark settings and may be
adjusted during world integration.

## Validation

The externalized models were verified against their
respective embedded-texture versions.

Geometry buffers, materials, accessors, transformations,
texture data and triangle counts were preserved.

The vegetation benchmark reached approximately 60 FPS
with 500 trees and 57 FPS with 1000 trees on Intel HD
Graphics 4000 using the Compatibility renderer.

These measurements were obtained in an isolated
environment without shadows and with a moving camera.
They do not represent full-game performance.

## Asset tools

See tools/assets/ for geometry optimization, texture
externalization and integrity verification utilities.
