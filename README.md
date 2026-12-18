# GLB Quick Look

[![Build and test](https://github.com/flipace/glb-quicklook/actions/workflows/build.yml/badge.svg)](https://github.com/flipace/glb-quicklook/actions/workflows/build.yml)

Select a `.glb` file in Finder and press **Space** to inspect the model.
The app adds interactive Quick Look previews and Finder thumbnails for
binary glTF 2.0 files. It leaves your default 3D editor alone.

| Action | Control |
| --- | --- |
| Orbit | Drag |
| Zoom | Scroll or pinch |
| Reset the camera | Double-click |
| Play an animation | Press Play or select a clip from the menu |

## Build and install

You need macOS 14 or newer, full Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).
Install XcodeGen with `brew install xcodegen` if you use Homebrew.

```sh
git clone https://github.com/flipace/glb-quicklook.git
cd glb-quicklook
./build.sh test
```

The script verifies the GLTFKit2 download against its pinned SHA-256,
generates the Xcode project, builds a locally signed app for your Mac,
and runs the model tests. Omit `test` for a build only.

1. Copy `.build/xcode/Build/Products/Release/GLBQuickLook.app` to your Applications folder.
2. Open the app once, then quit it. Keep the app in Applications.
3. Select a self-contained GLB in Finder and press Space.

If previews are missing, search System Settings for Quick Look extensions
and enable **GLB Preview** and **GLB Thumbnail**. For icons, check **Show
icon preview** in Finder's View Options. If Finder still uses the previous
provider, sign out and back in. To uninstall, move the app to the Trash.

## Rendering and limits

Both extensions run in the macOS sandbox and process models locally.
The preview loads off the main thread and uses Metal-backed SceneKit.
Animations start paused. The camera fits the model at rest, so a moving
character can leave the frame during playback.

Finder thumbnails reuse one renderer and process requests serially to
limit peak memory when opening a folder. They skip animation conversion
and size textures to the requested image, up to 512 pixels per edge.
Interactive previews allow textures up to 2048 pixels per edge. Each
model also has a total pixel budget across its material maps.

- Supports embedded textures including WebP, Meshopt compression and skinned meshes.
- External resources, Draco compression and Basis Universal textures are unsupported.
- File size and total declared buffer size are each capped at 512 MiB. The JSON chunk
  is limited to 32 MiB. These limits do not guarantee that a model fits in the
  memory or time available to a Quick Look extension.

## AI disclosure

This project was developed with OpenAI Codex. AI generated substantial
parts of the Swift code, tests, build configuration and documentation.
The implementation may contain mistakes. Review the code before installing
it, especially if you work with untrusted models. The app itself uses no AI
services and does not upload models.

## Dependency

[GLTFKit2 0.5.15](https://github.com/warrenm/GLTFKit2/tree/0.5.15) is
distributed under its [MIT license](GLTFKit2-LICENSE.txt).
