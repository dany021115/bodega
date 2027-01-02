# Components and licences

Bodega Android is part of Bodega (GPL-3.0-or-later). It includes:

| Component | Source | Licence |
|---|---|---|
| Avo (its core and key-mapping packages), with `patches/` | github.com/nizwar/avo, github.com/nizwar/avo_kit | Apache-2.0 |
| avo-vmm, Avo's engine | github.com/nizwar/avo, `engine/hvf` | BSD-3-Clause (`LICENSE-avo-vmm`; its crates in `avo-vmm-licenses.txt`) |
| gfxstream, the Vulkan loader and MoltenVK | see `gfxstream/licenses` | Apache-2.0 |
| SwiftProtobuf | github.com/apple/swift-protobuf | Apache-2.0 |

Avo's own notice is in `NOTICE-Avo`; the parts of it about Sparkle, fonts and the Bluetooth controller do not apply here, since they are not included.

Downloaded by the user, never included: Android (AOSP Cuttlefish), from Google's public build server; and, only if asked for, MindTheGapps, from its own releases.

Android is a trademark of Google LLC.
