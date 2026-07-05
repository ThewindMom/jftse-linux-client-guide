# Troubleshooting

This page separates harmless Wine log noise from the errors that mattered during testing.

## Harmless or Usually Harmless Messages

These messages can look scary, but they were not the root crash in testing:

```text
fixme:imm:ImmDisableTextFrameService Stub
fixme:imm:NotifyIME ... stub!
fixme:ntdll:NtQuerySystemInformation ...
fixme:service:QueryServiceConfig2W Level 6 not implemented
fixme:ver:GetCurrentPackageId ... stub
Could not find Wine Gecko. HTML rendering will be disabled.
mshtml:create_document_object Failed to init Gecko
```

The helper defaults to:

```sh
WINEDEBUG=-all,+err
```

That hides normal `fixme:` chatter while preserving real `err:` lines.

## Actual Crash Signatures

These lines indicate the game process is failing:

```text
err:virtual:allocate_virtual_memory out of memory
err:heap:unsafe_heap_from_handle Invalid handle
err:seh:NtRaiseException Unhandled exception code c0000005
Unhandled exception 0xc0000409
```

The most useful practical mitigations were:

1. Run `FantaTennis.exe` directly with `--game` after the launcher downloads the full client.
2. Use GE-Proton instead of plain Wine for gameplay.
3. Ensure the local `FantaTennis.exe` copy is marked `large address aware`.

## Check Runtime Selection

```sh
scripts/run-ft-client-linux.sh --game --probe-only
```

Expected:

```text
entry=game
runtime_kind=proton
winedebug=-all,+err
```

The Proton command should use `waitforexitandrun`, not plain `run`. This keeps the wrapper attached until the Wine process exits and avoids confusing cases where the terminal prompt returns while `FantaTennis.exe` is still alive.

## Check the 32-bit Address-Space Patch

```sh
objdump -p .jftse-client-linux/client/FantaTennis.exe | sed -n '1,24p'
```

Expected:

```text
large address aware
```

If the launcher updates/replaces `FantaTennis.exe`, rerun the helper. It reapplies the flag automatically.

## Why More RAM Does Not Fix It

The crash can say "out of memory" even when the Linux host has plenty of RAM. The game is a 32-bit Windows executable, so the relevant limit is the process virtual address space, not total machine memory.

`LARGE_ADDRESS_AWARE` improves the address-space ceiling under a 64-bit Wine/Proton environment, but it does not turn the game into a 64-bit process.

## If GE-Proton Stops Working

Try these in order:

1. Re-run `scripts/run-ft-client-linux.sh --game --probe-only` and confirm it still selects Proton.
2. Delete only the Proton prefix, not the downloaded client:

   ```sh
   rm -rf .jftse-client-linux/proton-ge11
   ```

3. Reinstall the last known-good GE-Proton release.
4. Try a newer GE-Proton release by setting:

   ```sh
   PROTON=/path/to/proton scripts/run-ft-client-linux.sh --game
   ```

Do not delete `.jftse-client-linux/client` unless you want to redownload the game files.
