#!/bin/bash
# Build and install Serene Journal for the current Linux user.
set -euo pipefail

name="serene-journal"
display_name="Serene Journal"
description="A calm, private journal that stays on your computer"
repo_url="https://github.com/skybridggeek/serene-journal.git"
prefix="${PREFIX:-$HOME/.local}"

usage() {
    cat <<EOF
Usage: ./install.sh [--uninstall]

Builds $display_name from this checkout and installs it into \$PREFIX
(default: \$HOME/.local), with a launcher entry and icon.

  --uninstall   Remove the installed binary, launcher entry and icon
  -h, --help    Show this help
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -f "$prefix/bin/$name" \
          "$prefix/share/applications/$name.desktop" \
          "$prefix/share/icons/hicolor/256x256/apps/$name.png"
    command -v update-desktop-database >/dev/null 2>&1 &&
        update-desktop-database "$prefix/share/applications" >/dev/null 2>&1 || true
    echo "Removed $display_name from $prefix."
    exit 0
fi

if [[ $# -gt 0 ]]; then
    usage >&2
    exit 2
fi

# A piped `curl ... | bash` has no checkout next to the script, so fetch one.
cleanup=""
source_path="${BASH_SOURCE[0]:-}"
if [[ -n "$source_path" && -f "$source_path" ]]; then
    root="$(cd "$(dirname "$source_path")" && pwd)"
else
    # Build on disk-backed storage: /tmp is a small RAM-backed tmpfs on many
    # Linux systems, too small for a Rust/Tauri release build.
    cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$cache_dir"
    cleanup="$(mktemp -d "$cache_dir/$name-install.XXXXXX")"
    trap 'rm -rf "$cleanup"' EXIT
    echo "Cloning $display_name..."
    git clone --depth 1 "$repo_url" "$cleanup/repo" >/dev/null
    root="$cleanup/repo"
fi

missing=()
for command in npm cargo rustc pkg-config; do
    command -v "$command" >/dev/null 2>&1 || missing+=("$command")
done
missing_libs=()
if command -v pkg-config >/dev/null 2>&1; then
    for lib in webkit2gtk-4.1 gtk+-3.0; do
        pkg-config --exists "$lib" || missing_libs+=("$lib")
    done
fi

if [[ ${#missing[@]} -gt 0 || ${#missing_libs[@]} -gt 0 ]]; then
    echo "Missing build dependencies: ${missing[*]} ${missing_libs[*]}" >&2
    echo >&2
    echo "On Arch / Omarchy:" >&2
    echo "  sudo pacman -S --needed base-devel cmake nodejs npm rust pkgconf \\" >&2
    echo "    webkit2gtk-4.1 gtk3 librsvg" >&2
    echo >&2
    echo "On Debian / Ubuntu:" >&2
    echo "  sudo apt install build-essential curl wget file libssl-dev libgtk-3-dev \\" >&2
    echo "    libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev nodejs npm cargo" >&2
    exit 1
fi

cd "$root"
echo "Installing frontend dependencies..."
npm ci --no-audit --no-fund
echo "Building $display_name (release)..."
./node_modules/.bin/tauri build --no-bundle

binary="src-tauri/target/release/$name"
if [[ ! -x "$binary" ]]; then
    echo "Build finished without producing $binary" >&2
    exit 1
fi

echo "Installing to $prefix..."
install -d "$prefix/bin" \
           "$prefix/share/applications" \
           "$prefix/share/icons/hicolor/256x256/apps"
install -m755 "$binary" "$prefix/bin/$name"
install -m644 "src-tauri/icons/128x128@2x.png" \
    "$prefix/share/icons/hicolor/256x256/apps/$name.png"

desktop="$prefix/share/applications/$name.desktop"
cat > "$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$display_name
Comment=$description
Exec=$prefix/bin/$name
Icon=$name
Terminal=false
Categories=Utility;Office;
StartupWMClass=$name
EOF

command -v update-desktop-database >/dev/null 2>&1 &&
    update-desktop-database "$prefix/share/applications" >/dev/null 2>&1 || true
command -v gtk-update-icon-cache >/dev/null 2>&1 &&
    gtk-update-icon-cache -q -t "$prefix/share/icons/hicolor" >/dev/null 2>&1 || true

echo
echo "Installed $display_name."
echo "Launch it from your app launcher, or run: $prefix/bin/$name"
if [[ ":$PATH:" != *":$prefix/bin:"* ]]; then
    echo "Note: $prefix/bin is not in your PATH."
fi
