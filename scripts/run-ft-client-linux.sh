#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLIENT_URL="${JFTSE_CLIENT_URL:-https://www.jftse.com/client/FantaTennis.7z}"
WORK_DIR="${JFTSE_CLIENT_DIR:-$ROOT_DIR/.jftse-client-linux}"
ARCHIVE="$WORK_DIR/FantaTennis.7z"
CLIENT_DIR="$WORK_DIR/client"
PREFIX_DIR="${WINEPREFIX:-$WORK_DIR/wineprefix}"
COMPAT_DIR="${STEAM_COMPAT_DATA_PATH:-$WORK_DIR/proton-ge11}"
WINE_DEBUG_CHANNELS="${WINEDEBUG:--all,+err}"
PROBE_ONLY=0
ENTRY="launcher"

usage() {
  cat <<'USAGE'
Usage: scripts/run-ft-client-linux.sh [--probe-only] [--game] [--client-dir PATH]

Downloads/extracts the public JFTSE launcher package and starts FT_Launcher.exe
or FantaTennis.exe through a Linux Windows-compatibility runtime.

Environment:
  JFTSE_CLIENT_URL  Override the client .7z URL.
  JFTSE_CLIENT_DIR  Override the local client work directory.
  WINEPREFIX        Override the Wine prefix directory.
  STEAM_COMPAT_DATA_PATH
                    Override the Proton prefix directory.
  WINE              Override the Wine executable.
  PROTON            Override the Proton executable.
  WINEDEBUG         Override Wine debug channels. Defaults to -all,+err.
USAGE
}

while (($#)); do
  case "$1" in
    --probe-only)
      PROBE_ONLY=1
      shift
      ;;
    --game)
      ENTRY="game"
      shift
      ;;
    --client-dir)
      if (($# < 2)); then
        echo "error: --client-dir requires a path" >&2
        exit 2
      fi
      WORK_DIR="$2"
      ARCHIVE="$WORK_DIR/FantaTennis.7z"
      CLIENT_DIR="$WORK_DIR/client"
      PREFIX_DIR="${WINEPREFIX:-$WORK_DIR/wineprefix}"
      COMPAT_DIR="${STEAM_COMPAT_DATA_PATH:-$WORK_DIR/proton-ge11}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

need_cmd() {
  command -v "$1" >/dev/null 2>&1
}

find_runtime() {
  if [[ -n "${PROTON:-}" ]]; then
    printf 'proton:%s\n' "$PROTON"
    return 0
  fi

  if [[ "$ENTRY" == "game" ]]; then
    for candidate in \
      "$WORK_DIR/runners/GE-Proton11-1/proton" \
      "$WORK_DIR/runners/GE-Proton10-34/proton"; do
      if [[ -x "$candidate" ]]; then
        printf 'proton:%s\n' "$candidate"
        return 0
      fi
    done
  fi

  if [[ -n "${WINE:-}" ]]; then
    printf 'wine:%s\n' "$WINE"
    return 0
  fi

  if need_cmd wine; then
    printf 'wine:%s\n' "$(command -v wine)"
    return 0
  fi

  if need_cmd wine64; then
    printf 'wine:%s\n' "$(command -v wine64)"
    return 0
  fi

  for candidate in \
    "$HOME/.steam/steam/steamapps/common/Proton - Experimental/proton" \
    "$HOME/.local/share/Steam/steamapps/common/Proton - Experimental/proton"; do
    if [[ -x "$candidate" ]]; then
      printf 'proton:%s\n' "$candidate"
      return 0
    fi
  done

  return 1
}

extract_client() {
  mkdir -p "$CLIENT_DIR"

  if [[ ! -f "$ARCHIVE" ]]; then
    if ! need_cmd curl; then
      echo "error: curl is required to download $CLIENT_URL" >&2
      exit 3
    fi
    curl -L --fail --show-error --output "$ARCHIVE" "$CLIENT_URL"
  fi

  if [[ ! -f "$CLIENT_DIR/FT_Launcher.exe" ]]; then
    if need_cmd 7z; then
      7z x -y "$ARCHIVE" -o"$CLIENT_DIR" >/dev/null
    elif need_cmd 7zz; then
      7zz x -y "$ARCHIVE" -o"$CLIENT_DIR" >/dev/null
    else
      echo "error: 7z or 7zz is required to extract $ARCHIVE" >&2
      exit 3
    fi
  fi
}

enable_large_address_aware() {
  local exe="$CLIENT_DIR/FantaTennis.exe"
  if [[ ! -f "$exe" ]]; then
    return 0
  fi

  perl -e '
    use strict;
    use warnings;
    my ($file) = @ARGV;
    open my $fh, "+<:raw", $file or die "open $file: $!";
    read($fh, my $dos, 64) == 64 or die "read DOS header: $!";
    substr($dos, 0, 2) eq "MZ" or die "$file is not a PE executable\n";
    my $pe_offset = unpack("V", substr($dos, 60, 4));
    seek($fh, $pe_offset, 0) or die "seek PE header: $!";
    read($fh, my $pe, 24) == 24 or die "read PE header: $!";
    substr($pe, 0, 4) eq "PE\0\0" or die "$file has an invalid PE header\n";
    my $chars = unpack("v", substr($pe, 22, 2));
    my $patched = $chars | 0x20;
    if ($patched != $chars) {
      seek($fh, $pe_offset + 22, 0) or die "seek characteristics: $!";
      print {$fh} pack("v", $patched) or die "write characteristics: $!";
      print "patched_large_address_aware=$file\n";
    }
    close $fh or die "close $file: $!";
  ' "$exe"
}

extract_client
enable_large_address_aware

launcher="$CLIENT_DIR/FT_Launcher.exe"
if [[ ! -f "$launcher" ]]; then
  echo "error: FT_Launcher.exe was not found after extraction" >&2
  exit 4
fi

target_exe="FT_Launcher.exe"
if [[ "$ENTRY" == "game" ]]; then
  target_exe="FantaTennis.exe"
  if [[ ! -f "$CLIENT_DIR/$target_exe" ]]; then
    echo "error: $target_exe was not found; run launcher mode once to download the full client" >&2
    exit 4
  fi
fi

runtime="$(find_runtime || true)"
if [[ -z "$runtime" ]]; then
  cat >&2 <<EOF
error: no supported Windows compatibility runtime found.

Install Wine or Proton, then rerun this helper. On Ubuntu:
  sudo dpkg --add-architecture i386
  sudo apt update
  sudo apt install wine64 wine32 winetricks

The client package is extracted at:
  $CLIENT_DIR
EOF
  exit 5
fi

runtime_kind="${runtime%%:*}"
runtime_cmd="${runtime#*:}"

echo "client_dir=$CLIENT_DIR"
echo "launcher=$launcher"
echo "entry=$ENTRY"
echo "target=$CLIENT_DIR/$target_exe"
echo "runtime_kind=$runtime_kind"
echo "runtime_cmd=$runtime_cmd"
echo "winedebug=$WINE_DEBUG_CHANNELS"

case "$runtime_kind" in
  wine)
    echo "launch_command=(cd $CLIENT_DIR && WINEPREFIX=$PREFIX_DIR WINEDEBUG=$WINE_DEBUG_CHANNELS $runtime_cmd $target_exe)"
    if ((PROBE_ONLY)); then
      exit 0
    fi
    mkdir -p "$PREFIX_DIR"
    cd "$CLIENT_DIR"
    exec env WINEPREFIX="$PREFIX_DIR" WINEDEBUG="$WINE_DEBUG_CHANNELS" "$runtime_cmd" "$target_exe"
    ;;
  proton)
    echo "launch_command=(cd $CLIENT_DIR && STEAM_COMPAT_DATA_PATH=$COMPAT_DIR WINEDEBUG=$WINE_DEBUG_CHANNELS $runtime_cmd waitforexitandrun $target_exe)"
    if ((PROBE_ONLY)); then
      exit 0
    fi
    mkdir -p "$COMPAT_DIR"
    cd "$CLIENT_DIR"
    exec env \
      STEAM_COMPAT_DATA_PATH="$COMPAT_DIR" \
      STEAM_COMPAT_CLIENT_INSTALL_PATH="$CLIENT_DIR" \
      STEAM_COMPAT_APP_ID="${STEAM_COMPAT_APP_ID:-5894}" \
      WINEDEBUG="$WINE_DEBUG_CHANNELS" \
      "$runtime_cmd" waitforexitandrun "$target_exe"
    ;;
  *)
    echo "error: unsupported runtime selector: $runtime_kind" >&2
    exit 6
    ;;
esac
