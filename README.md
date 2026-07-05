# JFTSE Fantasy Tennis Linux Client Guide

An unofficial, practical Linux guide for running the public **JFTSE / Fantasy Tennis** Windows client with Wine/Proton.

This repository does **not** contain the Fantasy Tennis client, game assets, server emulator, or original client source code. It only contains setup notes and a helper script that downloads the public client package from the JFTSE website.

## What Worked Best

Testing on Ubuntu 24.04 showed that the most stable path was:

```sh
scripts/run-ft-client-linux.sh --game
```

with a local **GE-Proton 11-1** runner.

| Runtime | Result |
| --- | --- |
| Ubuntu Wine 9.0 | Launcher can run, but the game may crash with 32-bit virtual-memory allocation failures. |
| WineHQ Staging 11.12 | Better Vulkan/DXVK behavior than Ubuntu Wine, but direct Wine still crashed during game startup in testing. |
| GE-Proton 11-1 | Best observed result. The game rendered and stayed alive during smoke testing. |

## Quick Start

### 1. Install Base Packages

On Ubuntu 24.04:

```sh
sudo dpkg --add-architecture i386
sudo apt update
sudo apt install curl p7zip-full wine wine32 wine64 winetricks binutils
```

`binutils` provides `objdump`, which is useful for checking whether the client was patched correctly.

### 2. Download or Clone This Guide

```sh
git clone https://github.com/ThewindMom/jftse-linux-client-guide.git
cd jftse-linux-client-guide
```

### 3. Run the Launcher Once

```sh
scripts/run-ft-client-linux.sh
```

The public JFTSE archive currently contains the launcher. The launcher downloads the full game client on first run.

Local files are stored under:

```text
.jftse-client-linux/
```

That directory is ignored by git.

### 4. Install GE-Proton Locally

The best tested runner was `GE-Proton11-1`:

```sh
mkdir -p .jftse-client-linux/runners
curl -L \
  -o .jftse-client-linux/runners/GE-Proton11-1.tar.gz \
  https://github.com/GloriousEggroll/proton-ge-custom/releases/download/GE-Proton11-1/GE-Proton11-1.tar.gz
tar -xzf .jftse-client-linux/runners/GE-Proton11-1.tar.gz \
  -C .jftse-client-linux/runners
```

### 5. Run the Game Directly

```sh
scripts/run-ft-client-linux.sh --game
```

In `--game` mode, the helper prefers:

```text
.jftse-client-linux/runners/GE-Proton11-1/proton
```

and uses this Proton prefix:

```text
.jftse-client-linux/proton-ge11
```

## What the Helper Script Does

`scripts/run-ft-client-linux.sh`:

1. Downloads `https://www.jftse.com/client/FantaTennis.7z`.
2. Extracts it into `.jftse-client-linux/client`.
3. Runs `FT_Launcher.exe` in launcher mode.
4. Runs `FantaTennis.exe` in `--game` mode.
5. Automatically marks the local `FantaTennis.exe` copy as `LARGE_ADDRESS_AWARE`.
6. Defaults to `WINEDEBUG=-all,+err` so harmless Wine stub noise is hidden while real errors stay visible.

The `LARGE_ADDRESS_AWARE` patch matters because the game is a 32-bit Windows executable. It cannot use 8 GB of memory, but this flag lets it use a larger 32-bit address space under a 64-bit Wine/Proton environment.

The patch is applied only to the local downloaded copy under `.jftse-client-linux/client`. It does not modify this repository's source files and does not redistribute a patched client.

## Useful Commands

Check what the helper would run:

```sh
scripts/run-ft-client-linux.sh --game --probe-only
```

Expected important lines:

```text
entry=game
runtime_kind=proton
winedebug=-all,+err
```

Check whether `FantaTennis.exe` is large-address-aware:

```sh
objdump -p .jftse-client-linux/client/FantaTennis.exe | sed -n '1,24p'
```

Look for:

```text
large address aware
```

Override the Proton runner:

```sh
PROTON=/path/to/proton scripts/run-ft-client-linux.sh --game
```

Override the Proton prefix:

```sh
STEAM_COMPAT_DATA_PATH=/path/to/proton-prefix scripts/run-ft-client-linux.sh --game
```

Show verbose Wine logs again:

```sh
WINEDEBUG=+all scripts/run-ft-client-linux.sh --game
```

## Common Log Lines

These are usually harmless Wine stub/noise messages:

```text
fixme:imm:ImmDisableTextFrameService Stub
fixme:imm:NotifyIME ... stub!
fixme:ntdll:NtQuerySystemInformation ...
fixme:service:QueryServiceConfig2W Level 6 not implemented
Could not find Wine Gecko. HTML rendering will be disabled.
mshtml:create_document_object Failed to init Gecko
```

These are the important crash signatures:

```text
err:virtual:allocate_virtual_memory out of memory
err:seh:NtRaiseException Unhandled exception code c0000005
Unhandled exception 0xc0000409
```

See [docs/troubleshooting.md](docs/troubleshooting.md) for more detail.

## Known Limitations

- This is not a native Linux or macOS port.
- The original client source code is not publicly included here.
- The public client is a 32-bit Windows executable.
- The 32-bit client cannot be given 8 GB of process memory.
- Proton behavior may change between releases. If a newer runner regresses, retry the last known-good GE-Proton release.
- Multiplayer stability may still depend on the server configuration and the exact client files downloaded by the launcher.

## Legal Notes

This repository is an unofficial compatibility guide. It does not redistribute the Fantasy Tennis client, game assets, or proprietary code. The helper downloads the public client package from the JFTSE website and stores it locally on your machine.
