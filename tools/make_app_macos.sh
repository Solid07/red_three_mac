#!/usr/bin/env bash
# Package build/macos/red_three into a self-contained macOS app bundle (build/macos/Red Three.app).
#   tools/make_app_macos.sh [--build-dir <dir>] [--textures <path-to-GLRE64-or-parent>]
# Bundles all non-system dylibs (Homebrew's SDL3, libpng, zstd, ...) into Contents/Frameworks/
# and rewrites their install names, so the app runs on Apple Silicon Macs without Homebrew.
# Adapted from Red Two Plus's tools/make_app_macos.sh (MIT).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
build="$root/build/macos"
textures=""

while [ $# -gt 0 ]; do
    case "$1" in
    --build-dir) build="$(realpath -m "$2")"; shift 2 ;;
    --textures) textures="$2"; shift 2 ;;
    *) build="$1"; shift ;;
    esac
done

bin="$build/red_three"
app="$build/Red Three.app"

[ -x "$bin" ] || { echo "missing $bin (run tools/build_macos.sh first)" >&2; exit 1; }

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/red_three"
chmod +w "$app/Contents/MacOS/red_three"

# Bundle all non-system dylibs recursively and rewrite load paths to @executable_path/../Frameworks/
python3 - "$app/Contents/MacOS/red_three" "$app/Contents/Frameworks" << 'PYEOF'
import os, shutil, subprocess, sys

main_bin, fw_dir = sys.argv[1], sys.argv[2]

def deps_of(path):
    out = subprocess.check_output(["otool", "-L", path], text=True)
    res = []
    for line in out.splitlines()[1:]:
        dep = line.strip().split(" (compatibility")[0]
        if not dep or dep.startswith("/System/") or dep.startswith("/usr/lib/"):
            continue
        if dep.startswith("@executable_path/") or dep.startswith("@loader_path/"):
            continue
        res.append(dep)
    return res

def resolve_dep(dep, parent_real):
    if dep.startswith("@rpath/"):
        name = dep[len("@rpath/"):]
        for cand_dir in (os.path.dirname(parent_real), "/opt/homebrew/lib", "/usr/local/lib"):
            cand = os.path.join(cand_dir, name)
            if os.path.exists(cand):
                return os.path.realpath(cand)
        for base in ("/opt/homebrew/opt", "/usr/local/opt"):
            if os.path.isdir(base):
                for entry in os.listdir(base):
                    cand = os.path.join(base, entry, "lib", name)
                    if os.path.exists(cand):
                        return os.path.realpath(cand)
        raise RuntimeError(f"cannot resolve {dep} referenced by {parent_real}")
    return os.path.realpath(dep)

copied = {}
queue = [(main_bin, os.path.realpath(main_bin))]
while queue:
    target, real_target = queue.pop(0)
    for dep in deps_of(target):
        real_dep = resolve_dep(dep, real_target)
        base = os.path.basename(dep) if not dep.startswith("@rpath/") else dep[len("@rpath/"):]
        dst = os.path.join(fw_dir, base)
        if base not in copied:
            shutil.copy2(real_dep, dst)
            os.chmod(dst, 0o755)
            subprocess.run(["install_name_tool", "-id", f"@executable_path/../Frameworks/{base}", dst], check=True)
            copied[base] = real_dep
            queue.append((dst, real_dep))
        subprocess.run(["install_name_tool", "-change", dep, f"@executable_path/../Frameworks/{base}", target], check=True)

print(f"Bundled {len(copied)} dynamic libraries into Contents/Frameworks/")
PYEOF

# res/red_three.png into an .icns bundle icon
if [ -f "$root/res/red_three.png" ] && command -v sips >/dev/null && command -v iconutil >/dev/null; then
    iconset="/tmp/red_three_$$.iconset"
    icns="/tmp/red_three_$$.icns"
    rm -rf "$iconset" "$icns"
    mkdir -p "$iconset"
    for sz in 16 32 128 256 512; do
        sips -s format png -z $sz $sz "$root/res/red_three.png" --out "$iconset/icon_${sz}x${sz}.png" >/dev/null
        sz2=$((sz * 2))
        sips -s format png -z $sz2 $sz2 "$root/res/red_three.png" --out "$iconset/icon_${sz}x${sz}@2x.png" >/dev/null
    done
    iconutil -c icns "$iconset" -o "$icns"
    cp "$icns" "$app/Contents/Resources/red_three.icns"
    rm -rf "$iconset" "$icns"
fi

# Optionally embed a texture pack inside Contents/Resources/textures/GLRE64/
if [ -n "$textures" ]; then
    src_tex="$textures"
    [ -d "$textures/GLRE64" ] && src_tex="$textures/GLRE64"
    mkdir -p "$app/Contents/Resources/textures"
    cp -R "$src_tex" "$app/Contents/Resources/textures/GLRE64"
fi

cat > "$app/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Red Three</string>
    <key>CFBundleDisplayName</key>
    <string>Red Three</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.typingturtle.red-three</string>
    <key>CFBundleVersion</key>
    <string>0.3.1</string>
    <key>CFBundleShortVersionString</key>
    <string>0.3.1</string>
    <key>CFBundleExecutable</key>
    <string>red_three</string>
    <key>CFBundleIconFile</key>
    <string>red_three</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
</dict>
</plist>
EOF

# Ad-hoc sign so the modified Mach-O binaries and dylibs run cleanly on Apple Silicon
codesign --force --deep --sign - "$app"

echo "Created standalone app: $app"