# macOS port notes

Red Three running natively on macOS (Apple Silicon). A port of the Linux build
(`tools/build_linux.sh`), with a `tools/build_macos.sh` to match.

## What it took

The recompiler emits plain C++ and Aurora already had an APPLE path (Metal via Dawn,
SDL3), so the generated code and renderer needed no changes. Everything else was
platform glue the runtime already had branches for (Windows, Linux, Android):

- `CMakeLists.txt` — `APPLE` branches: generated code and the runtime compile like the
  Android ones (`-O2`, no stack protector, no CET/PIE options the macOS toolchain lacks);
  the executable links with `-rdynamic` only (macOS arm64 is always position-independent).
- `src/runtime/memory.cpp`
  - MEM1's shared object: `memfd` (Linux) → `shm_open` + immediate `shm_unlink` (macOS).
  - `reserve()`: macOS has no `MAP_FIXED_NOREPLACE`; the fixed addresses (guest memory at
    2 TiB, fiber stacks at ~2.06 TiB) are empty on macOS anyway, so plain `MAP_FIXED` works
    and **R2_FAST_MEM stays on** (verified: the 2 TiB reservation succeeds).
  - `hostLayout()`: no `dl_iterate_phdr`/ELF on macOS; the exe's base comes from `dladdr`.
    Because macOS (Apple Silicon) has no non-PIE executables, the exe's base is random each
    run, so **save states load only into the session that saved them** — the same limitation
    the Android build has. The game's own memory-card saves are unaffected.
  - SIGSEGV: no ucontext on macOS (its header wants `_XOPEN_SOURCE` and has no `pc`), and no
    ESR record in the signal frame; fault direction is unknown, so the log says "read".
    The commit-past-MEM1 behaviour doesn't depend on it.
- `src/runtime/runtime.h` — `gettid()` shim via `pthread_threadid_np` (macOS has no gettid).
- `src/runtime/events.cpp` — `prctl(PR_SET_TIMERSLACK)` is Linux-only; skipped on macOS.

Not ported (upstream behaviour for other platforms): the self-updater (Windows/Linux
AppImage only; irrelevant with `R2_RELEASE=OFF`), and macOS code-signing/notarization
(the binary runs unsigned, like a dev build).

## Building

```
python3 tools/extract_resource_code.py "<path to your .rvz>" <rescode dir>
tools/build_macos.sh --disc "<path to your .rvz>" -DR2_EXTRA_CODE=<rescode dir>
open build/macos/red_three   # or build/macos/red_three from a terminal
```

Needs Xcode command line tools (clang), cmake, ninja, git, python3. First build takes a
while (recompiling main.dol into ~96 large C++ files, then compiling them).

Settings, saves and logs: `~/Library/Application Support/Red Three/`.

## Triple screen (macOS multi-monitor)

Settings → Screen → "Triple screen" (or `triple_screen=1` in settings.ini) spans the window,
borderless, over every display (set them side by side in the system's display settings), and
"Aspect ratio → Match the window" (`aspect=5`) then renders the whole span (16:3 on three 16:9
displays). The toggle takes effect live from the F1 menu. "Horizontal FOV" (`fov=0..200`,
Display page) scales how much wider the camera sees than the picture: 0% the GameCube's own
view, 100% the display's span, more a view wider than the screen. Ultrawide is
the Aspect ratio choices themselves (16:9, 16:10, 21:9). The span goes past the aspects Red Two
was tested at (32:9 ran out of ARAM in one Rogue Leader intro): if a mission or intro stops with
"Out of ARAM memory", turn "Draw the whole wide view" off or use a narrower aspect.

Verified on three 1920x1080 displays: the window spans 5760x1080 and the game draws edge to
edge (select mission, cinematics with their own letterbox).

## Verified

- Boots to the launcher and into the game on Apple M4 Pro / macOS 26, Metal backend,
  59.9 fps, MusyX sound (Pro Logic II mix), extracted resource code running recompiled,
  gamepad (PS4 over USB) recognized.