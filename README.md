# Red Three for macOS

Run **Star Wars: Rogue Squadron III – Rebel Strike** on an Apple Silicon Mac using Metal. Play on a single display, use an ultrawide monitor, or span multiple displays with one continuous view.

This fork of [TypingTurtle’s Red Three](https://github.com/TypingTurtle/red_three) adds a macOS build, **Triple screen** mode and a **Horizontal FOV** slider. The build translates the GameCube game code from your own US disc image into C++ and compiles it into a native executable. No game code or assets are included here.

![Rebel Strike running across three side-by-side displays on macOS](docs/triple_screen.jpg)

*Three 1920 × 1080 displays form a single 5760 × 1080 view.*

[Build on macOS](#build-on-macos) · [Set up multiple displays](#set-up-multiple-displays) · [Controls](#controls) · [Troubleshooting](#troubleshooting)

## Build on macOS

You’ll need an **Apple Silicon Mac**, Xcode Command Line Tools (Clang and Git), Python 3, CMake 3.25 or newer, and Ninja. Use your own **USA GameCube disc image** (`GLRE64`). The resource extractor accepts ISO, GCM, RVZ and WIA. For RVZ and WIA, it supports Zstandard compression or no compression.

If you need the Command Line Tools, run `xcode-select --install` and finish the installer. With [Homebrew](https://brew.sh), you can install the remaining tools and the Zstandard library with `brew install python cmake ninja zstd`.

### 1. Clone this fork

Choose a checkout path without spaces so the build script can apply the Aurora patches.

```bash
git clone --recurse-submodules https://github.com/Solid07/red_three_mac.git
cd red_three_mac
```

### 2. Extract the resource code and build

Replace the example path with your disc image. Keep the quotes if the filename contains spaces. Extracting the extra code lets the compiler handle cinematics that would otherwise run slowly and cause audio dropouts.

```bash
DISC="$HOME/Games/Rebel Strike.rvz"
RESCODE="$PWD/build/rescode"

python3 tools/extract_resource_code.py "$DISC" "$RESCODE" &&
bash tools/build_macos.sh --disc "$DISC" -DR2_EXTRA_CODE="$RESCODE"
```

The script selects Rebel Strike (`GLRE64`) automatically. The first build compiles the entire game and can take a while. For incremental builds, run `cmake --build build/macos`. Keep generated code and extracted files private.

### 3. Launch the game

```bash
./build/macos/red_three
```

Keep the disc image available for game data. Select it if the launcher prompts you, then allow time for shader preparation on the first launch.

**Save your progress in the game before quitting.** Memory-card saves persist across launches. On macOS, a save state made with F5 can only be restored during the same session.

## Set up multiple displays

1. In **System Settings → Displays**, extend the desktop and arrange the displays side by side.
2. In the game, press **F1** or the controller’s **Back / Select / Minus** button. Go to **Display → Screen** and enable **Triple screen**.
3. Check that **Aspect ratio** reads **Match the window**. The borderless window spans every display, so include only the displays you want in the extended desktop. This mode needs at least two displays and disables fullscreen.
4. Enable **Draw the whole wide view** and start with **Horizontal FOV** at **100%**. This matches the camera to the display span. Lower it toward **0%** for the original GameCube view, or increase it up to **200%** for more peripheral vision.

On a single ultrawide monitor, leave **Triple screen** off and choose the matching aspect ratio, such as **21:9**.

## Controls

| Action | Keyboard |
| --- | --- |
| Fly or move | WASD or arrow keys |
| A / B | Space / Left Shift |
| X / Y / Z | E / Q / R |
| L / R triggers | 1 / 2 |
| D-pad / C-stick | T F G H / I J K L |
| Start / Settings | Enter / F1 |
| Toggle fullscreen | F11 |
| Save / Load state | F5 / F8 |
| Change state slot | F6 / F7 |

Hold **B** (Left Shift) for about a second to skip a cinematic. Remap buttons under **Controls**. For split-screen co-op or versus, connect a second controller or choose **Controls → Multiplayer → Player 2 → Keyboard**.

## Troubleshooting

Settings, memory-card saves and logs live in `~/Library/Application Support/Red Three/`.

- **`libzstd not found` during extraction** — If you installed Zstandard with Homebrew, run `export RT_ZSTD_DLL="$(brew --prefix zstd)/lib/libzstd.dylib"` in the same terminal and repeat step 2.
- **Missing scenery or flicker at the edges** — Try a narrower aspect ratio or lower the field of view. Some missions have [known widescreen issues](docs/KNOWN_ISSUES.md).
- **`Out of ARAM memory`** — Try a narrower aspect ratio. Turning off **Draw the whole wide view** can also help, but may hide objects at the sides and disables the FOV adjustment.

The [macOS port notes](docs/MACOS_PORT.md) document a launch into gameplay on an M4 Pro running macOS 26 with Metal, audio and a USB PS4 controller. The Mac build has no built-in updater and is distributed here as source.

For [macOS or multi-display issues](https://github.com/Solid07/red_three_mac/issues), include your Mac model, macOS version, display layout, mission and steps to reproduce. Attach the relevant log from `~/Library/Application Support/Red Three/logs/` and a screenshot for graphics problems. For issues shared with upstream, use the [Red Three issue tracker](https://github.com/TypingTurtle/red_three/issues).

## Credits and license

[TypingTurtle](https://github.com/TypingTurtle) adapted [Red Two](https://github.com/gminustwo/red_two) for Rebel Strike in [Red Three](https://github.com/TypingTurtle/red_three). See the upstream project for Windows, Linux and Steam Deck builds. Thanks to [gminustwo](https://github.com/gminustwo) and the Red Two contributors for the recompiler, runtime, graphics, audio, input, menus and launcher. The [original Red Two README](docs/RED_TWO_README.md) is preserved here.

The [MIT License](LICENSE) covers the project’s own code. It does not cover game code generated from your disc or the game’s assets.

Star Wars, Rogue Leader and Rebel Strike are trademarks of Lucasfilm Ltd. GameCube is a trademark of Nintendo. This project is independent of Lucasfilm and Nintendo and has no endorsement from either company.

## Borrowed fixes

Red Three also incorporates the following fixes from Red Two.

- **[Red Two](https://github.com/gminustwo/red_two)** (gminustwo, rengar-91948):
  - ARAM is 16 MiB, as on a GameCube; the SDK's size check no longer misreads it (Red Two issue
    #57, commit `e80431a`, the same rule as Dolphin's).
  - The renderer handles texture matrices loaded at any row (`1dc6989`), unknown blend logic ops drawn as a
    copy instead of stopping (`db4d14f`), and ripple offsets in stages that sample no texture
    (water reflections, Red Two issue #60, `d88b057`).
  - CISO disc images (`09a328c`, rengar).
  - Faster float loads, and "Full CPU speed" on SteamOS (`fdee314`).

