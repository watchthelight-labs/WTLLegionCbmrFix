# How LegionCbmrFix works

## The problem

The Legion 5 15IAX10 BIOS (S2CN26WW) carries Microsoft's `cbmr_driver.efi` inside the firmware image and loads it on every boot. It is not a `Driver####` entry, not a SysPrep or PlatformRecovery entry, and not on the Windows ESP, so it can't be turned off from `bcdedit` or the boot menu. It loads at its PE preferred base, 0x180000000, as 41 pages of `EfiBootServicesCode`.

Boot-services memory belongs to the firmware until `ExitBootServices()`, then the OS may reuse it. macOS does, and the pages end up in the VM. Every panic seen here named a page in that range (0x180018000, 0x18001f000, 0x180028000), always in `vm_page_validate_no_references` when the page was being freed. The exact way the page stays referenced wasn't traced further. The working theory is that something firmware-side (a runtime callback or DMA the cbmr driver set up) still touches the range after the handoff, but that part is unverified.

How it was found:
1. A reproducer that maps, touches and unmaps 16 GB in a loop panicked in 4.5 to 10 minutes, with any GPU driver set or none.
2. All panics hit the same few physical pages.
3. OpenShell `memmap` showed those pages as `BS_Code` 0x180000000 to 0x180028fff.
4. `dmem` over the range showed a PE image whose debug directory names `cbmr_driver.pdb`.

## What the driver does

`src/LegionCbmrFix.c`, about 100 lines, freestanding (its own minimal UEFI type definitions, no EDK2):

1. `LocateHandleBuffer(ByProtocol, EFI_LOADED_IMAGE_PROTOCOL)` to list every loaded image.
2. For each one (skipping itself and anything over 2 MiB), search the image bytes for `cbmr_driver`. The PDB path in the debug directory contains it, so this matches without parsing PE headers.
3. On a match, `UnloadImage()` it. For an image that has been started, the UEFI spec has this call run the image's unload handler and, only if that returns success, free the image. An image without an unload handler gets `EFI_UNSUPPORTED` and stays loaded with its pages allocated. Whether the cbmr image has a handler, and how this firmware's core behaves, has not been read from the firmware; the status in step 5 is how to find out.
4. Then `AllocatePages(AllocateAddress, EfiReservedMemoryType)` over the same range, so the pages are reserved again and listed as reserved in the memory map macOS reads. If the image wasn't found, the default 0x180000000 / 41 pages is reserved anyway; if something else owns that range the call fails and nothing happens.
5. Store a 40-byte record in the volatile variable `4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:legion-cbmr` (OpenCore's vendor GUID, readable from macOS with `nvram`): magic `RBMC`, found flag, base, page count, and the two EFI status codes.

If the unload status is `unsupported` (`0x8000000000000003`), the pages were not freed, so the `AllocatePages()` call over the same range cannot succeed either (expect `not found`, `0x800000000000000e`). Then the panics stopped, if they did, for some other reason, and this text would be wrong. If both read `success`, the order above is what happened.

Why both steps: if the unload succeeds, it frees the pages back to the firmware pool, and unloading alone would then hand them to macOS as free memory, which is what the panics came from. (If the unload reports `unsupported`, nothing was freed; see the status note above.) Reserving alone would leave the driver running. Doing both keeps the image from running any further and keeps macOS away from the memory it used.

## Risks

- `UnloadImage()` on a driver that installed protocols other drivers use could break those drivers. Nothing in the boot path here depends on cbmr (its job is cloud reinstall of Windows from the firmware menu, which this doesn't affect on a normal boot).
- The reserved 164 KiB is lost to macOS. That's the trade.
- No NVRAM writes to flash, no changes to the firmware or the ESP beyond the file you copy in.

## Reading the result

The variable is volatile and the driver saves the two statuses nowhere else, so they are gone at power off. No captured output of `tools/cbmr-status.sh` is kept in this repository: the README's "unload and reserve both succeed" is a report, not a file you can check. If you run the driver on another machine, please send the output of the script in an issue.

`tools/cbmr-status.sh` decodes the variable. Raw, `nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:legion-cbmr` prints it percent-encoded: `RBMC%01%00%00%00` then base, pages and the two statuses, little-endian 64-bit each. A status of 0 is success; errors have the top bit set (`0x800000000000000e` is NOT_FOUND).
