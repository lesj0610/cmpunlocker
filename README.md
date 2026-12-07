<div align="center" style="text-align: center;">
  <img width="1280" height="300" alt="cmpunlocker banner" src="https://github.com/user-attachments/assets/6edceb8e-afcb-43a4-b5b2-4321d81284d1" />
</div>

---

## What is cmpunlocker?

<p>
  cmpunlocker restores numerous features that are restricted in firmware/OTP configuration of the NVIDIA CMP 170HX. cmpunlocker has been featured by multiple outlets like wccftech, Tom's Hardware and LinusTechTips.
</p>

<table>
  <tr>
    <td><a href="https://www.youtube.com/watch?v=pvSdeU13hKc" title=""><img src="https://github.com/user-attachments/assets/be0a9cab-19b6-47c4-91cd-cb6a98be406f"></a></td>
    <td><a href="https://www.tomshardware.com/pc-components/gpus/nvidia-crypto-mining-gpus-hacked-to-restore-locked-away-vram-in-order-to-feed-ai-boom-software-mod-unlocks-64gb-of-vram-on-usd250-cmp-170hx" title="Article by Tom's Hardware"><img src="https://github.com/user-attachments/assets/e801b2b3-3002-4346-a9ad-6b228ef62b6a"></a></td>
    <td><a href="https://wccftech.com/nvidia-cmp-170hx-8-10-gb-prices-explode-over-1000-usd-as-tool-unlocks-hidden-64-80gb-vram/" title="Article by wccftech"><img src="https://github.com/user-attachments/assets/475b5acf-999b-430c-8ede-1c39e9fd6b97"></a></td>
  </tr>
</table>

**[Join our Discord community](https://discord.gg/CdHSakKSFv)** for support and discussions.

---

## Proof of Concept

Below are memory and performance results after applying the unlock:

<table>
  <tr>
    <td><b>Memory Unlock Results</b></td>
  </tr>
  <tr>
    <td><img alt="memory unlock" src="https://github.com/user-attachments/assets/ae062bd8-e3a7-4e73-b9a4-fbcde53f3c7b" width="100%" style="max-width: 900px;" /></td>
  </tr>
</table>

<table>
  <tr>
    <td><b>Performance Benchmarks (<a href="https://github.com/ProjectPhysX/OpenCL-Benchmark">OpenCL-Benchmark</a>)</b></td>
  </tr>
  <tr>
    <td><img alt="performance benchmarks" src="https://github.com/user-attachments/assets/2501506d-420f-4014-9574-b1bd0290eb60" width="100%" style="max-width: 900px;" /></td>
  </tr>
</table>

---

## Requirements

- Linux (x86-64)
- Root access
- NVIDIA CMP 170HX
- **nvidia-open driver userspace installed, matching the version cmpunlocker builds** (`libnvidia-ml.so.<version>`, `nvidia-smi`, firmware under `/lib/firmware/nvidia/<version>`) — see `driver/DEFAULT_VERSION` for the default; the kernel module and this driver userspace must be the exact same version or the GPU will fail to attach after reboot. This is the **driver** version, not the CUDA toolkit version (`nvcc --version` / `libcudart.so.*`) — CUDA has its own, looser compatibility rules and is not what this check looks at
- Kernel headers matching the running kernel (`linux-headers-$(uname -r)` / `kernel-devel`)
- Secure Boot disabled (patched modules are unsigned)
- Network access on first install (downloads matching stock `open-gpu-kernel-modules` sources)
- Python 3 (used at build time to select 8GB/10GB geometry)

---

## Install

To install cmpunlocker, run the following command:

```bash
sudo ./install.sh
```

To force a certain memory profile, use the `--profile` option:

```bash
sudo ./install.sh --profile=8gb    # 8GB card → 64GB unlock
sudo ./install.sh --profile=10gb   # 10GB card → 40GB unlock
```

Then perform a reboot.

### Experimental: 8GB → 80GB (`--profile=8gb80`)

8GB cards (`10de:20c2`) share one PCI device ID with the regular 64GB unlock,
so the installer cannot tell which target a card supports and never picks
this profile on its own. Auto-detection always selects `8gb` (64GB); 80GB has
to be requested explicitly:

```bash
sudo CMPUNLOCKER_CONFIRM_EXPERIMENTAL_80GB=1 ./install.sh --profile=8gb80
```

The installer refuses to run without that environment variable, and refuses
`--profile=8gb80` outright on anything other than an 8GB-only inventory.

`--profile=8gb80` builds a different module from `--profile=8gb`: it writes
the real 80GB geometry at GSP boot (CFG1 `0x02779000`, LMR `0x0000028B` =
MAG 40 << SCALE 11 = 81920 MiB, FB size `0x1400000000`, the same CFG1/LMR pair
as A100-80GB). After a reboot the card comes up at 81920 MiB with no extra
module options.

The `RmCmpUnlocker170hxForce80gb` registry dword from the first version of
this profile is no longer needed. On an `8gb80` build it is a no-op; on a
regular `8gb` build it only inflates the reported FB size while LMR stays at
the 64GB value, so do not set it.

**Hardware requirement.** This has been validated only on 8GB cards whose
floorsweeping fuses were modified (outside this repo) so that all 10 FBPs
are enabled. On the tested card `nvidia-smi` reports 81920 MiB, ECC stays
enabled, and a 75 GiB unique-pattern write/readback test across the full
span passes with zero mismatches (no aliasing). The installer does not check
the FBP count. On an unmodified 8GB card use the default `8gb` profile: if
the enabled FBPs cannot back 80GB, accesses past the real capacity can
silently alias instead of erroring — **data corruption, not a crash.** After
installing, verify with a full-span write/readback test before trusting the
extra memory.

## What Gets Unlocked

<table>
  <tr>
    <th>Feature</th>
    <th>Status</th>
  </tr>
  <tr>
    <td>Full SM compute throughput (SS0/SS1)</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>Memory geometry (64GB on 8GB cards, 40GB on 10GB cards; 80GB on 10-FBP 8GB cards with <code>--profile=8gb80</code>, experimental)</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>PCIe Gen 2/3 speeds (Gen3 when the card's fuse allows it)</td>
    <td>Working ✓</td>
  </tr>
    <tr>
    <td>Error-Correcting Code (ECC) DRAM and SRAM </td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>Full BAR1 Size (64GB)</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>JTAG (Host2Jtag register access)</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>VFIO-based passthrough</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>GPU profiling</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>Persistence across reboot (patched modules)</td>
    <td>Working ✓</td>
  </tr>
  <tr>
    <td>Full-VRAM stability (unbacked top HBM region excluded)</td>
    <td>Working ✓</td>
  </tr>
</table>

---

## Uninstall

To uninstall cmpunlocker, run the following command:

```bash
sudo ./remove.sh --yes
```

Then perform a reboot.

## Contributions

Please read [docs/CONTRIBUTING.md](https://github.com/amoghmunikote/cmpunlocker/blob/master/docs/CONTRIBUTING.md) before opening a PR.

## Support & Community

Having issues? Need help? Join our [Discord community](https://discord.gg/CdHSakKSFv) to discuss with other users and get support.

---

## Fork note: late-PMA clamp

This fork keeps `memmgrSec2DebugLateExtendHighPmaRegion` registering the high reserved region with the PMA, with the unbacked top HBM sliver — the last ~150 MiB with no real memory behind it — clamped off (region limit capped at 62 GiB). Upstream now leaves that whole region reserved because it backs WPR2, which gives up the memory entirely. Registering it without the clamp is what makes filling VRAM to the very top (a large matmul, a full KV cache) crash with `Xid 31 ... FAULT_INFO_TYPE_REGION_VIOLATION` at a bogus address; with the clamp the bad sliver is dropped, leaving ~63.4 GiB of good, fully usable VRAM, and allocating past it returns a clean out-of-memory error instead of a hard fault. (Clamp originally by tlswotj, verified on 3× CMP 170HX.)

## Fork note: driver version selection and userspace version matching

Patch-apply and successful compile against a given `open-gpu-kernel-modules`
release does **not** imply the patched kernel module will actually boot (GSP
Booter accepting the unlock payload) on real hardware. On 2026-10-25,
`615.78.08` applied cleanly and compiled, but real-hardware testing found GSP
Booter rejecting the payload (`status=0x1c`, 12/12 attempts) and GSP boot
failing 4/4, with a kernel Oops during the failure cleanup path — hypothesized
to be a different GSP booter ucode shipped in that release versus
`610.43.02`/`615.71.09` (which share identical booter image/signature
hashes).

Because of this, `driver/VERSION` (the list of versions this fork's patches
apply to) and `driver/DEFAULT_VERSION` (the version actually used when
`CMPUNLOCKER_DRIVER_VERSION` is unset) are intentionally separate files.
Adding a new version to the supported list does not change the default — a
version is only promoted to default after real-hardware GSP boot is
re-verified, not merely patch-apply + compile success.

`driver/KNOWN_BOOT_FAILURES` lists versions that are in `driver/VERSION`
(so the patches apply and compile) but are *known* to fail GSP Booter / GSP
boot on real hardware (currently `615.78.08`). Both `build.sh` and
`install.sh` refuse to build/install against a version listed there, even if
it's explicitly requested via `CMPUNLOCKER_DRIVER_VERSION` or already
installed as the system's userspace driver — unless
`CMPUNLOCKER_ALLOW_KNOWN_BOOT_FAILURE=1` is explicitly set. This check runs
*before* `install.sh` touches any existing DKMS modules.

`build.sh` also detects the installed userspace **driver** version (preferring
whatever `ldconfig`'s cache currently maps `libnvidia-ml.so.1` to -- a good
signal of the active version, but not a hard guarantee, since the cache can
be stale if `ldconfig` hasn't been re-run since the last library change, or
bypassed at actual load time by `LD_LIBRARY_PATH` -- falling back to scanning
`libnvidia-ml.so.<version>` files on disk and refusing to guess if more than
one distinct version is found) and refuses to build a kernel module at a
different version unless
`CMPUNLOCKER_ALLOW_VERSION_MISMATCH=1` is explicitly set — NVIDIA requires
the kernel module and driver userspace (`libnvidia-ml`, `nvidia-smi`; not the
separately-versioned CUDA toolkit) to match exactly, and a mismatched module
will build/install fine but fail to attach after reboot.

`install.sh` runs this same `build.sh` preflight (`CMPUNLOCKER_CHECK_ONLY=1`)
*before* removing any conflicting DKMS modules. The preflight only reaches
static input checks — driver version support, kernel headers, required
tools, `driver/KNOWN_BOOT_FAILURES`, the kernel-module/userspace version
match, and parsing the profile's `cfg1`/`lmr`/`fb_bytes` constants — and exits
before downloading, patch-applying, rewriting geometry, or compiling source,
so it catches a bad/mismatched driver version or an unparseable profile
before the previous working nvidia-open install is touched. This does not
cover every failure mode — a download, patch-apply, geometry-rewrite,
compile, or module-load failure in the real build step that runs *after*
DKMS removal can still leave the system without a loaded nvidia driver until
the install is rerun successfully.

## Fork note: PCIe Gen2/Gen3 fuse-gated retrain

The CMP 170HX ships locked to Gen1 link speed. `pcie-gen2.patch` and `pcie-gen2-probe-retrain.patch` reprogram the PHY (`NV_XP_PL_LINK_CONFIG_0`, LTSSM target rate, upstream-bridge `LNKCTL2`/`LNKCTL`) and force a retrain after the driver is up. On a fuse-clear card the retrain additionally replays the VBIOS-suppressed Gen3 PHY-init (see *Gen3 PHY-init replay* below) so the Gen3 target actually holds instead of falling back to Gen2.

Unlike the 8GB→80GB memory-geometry unlock above, PCIe link speed on this card has a real, publicly-documented hardware ceiling: `OPT_DISABLE_GEN3_SPEED` at BAR0 offset `0x820250`. The retrain code reads that fuse bit and treats it as the only ceiling. For each target speed it first advertises that speed through `XVE_OVR` (`0x8872c`) and then raises the link rate; the advertised `LINK_CAP` speed (`0x88084`) is not used as a clamp, because `XVE_OVR` is what raises it:

- Fuse **clear** → target Gen3, falling back to Gen2 then Gen1 if the LTSSM doesn't actually train up (verified via `PCI_EXP_LNKSTA_CLS` after each attempt, not assumed).
- Fuse **set** (the factory state on every 170HX) → Gen2 is the ceiling; Gen3 is never requested.

### Gen3 PHY-init replay (why advertise + retrain alone lands back on Gen2)

The CMP 170HX VBIOS suppresses the A100 DevInit Gen4 PHY-init block, so writing the
`LINK_CONFIG_0` rate field and asking for a retrain leaves the PHY uninitialised and the
link settles back at Gen2 — the "Gen3 retrain did not take" case. When the fuse allows
Gen3, `nv_cmp170hx_gen3_phyinit()` now primes the PHY once before the retrain loop:

- **Phase A — the Gen3 step.** Program `0x8841c` / `0x8c2c0` / `0x880a8` / `0x8c1c0` /
  `0x88610` / `0x8c040`, then drive the LTSSM through Recovery via `DL_MGR` (`0x8b8c0`),
  reading the LTSSM field back rather than trusting it. Nothing above Gen2 can train
  straight from 5 GT/s, so this intermediate step is required. "Perform Equalization" is
  then requested on both ends through the Secondary PCIe Extended Capability.
- **Phase B — the suppressed PHY-init.** Replay the block the VBIOS skips: EQ presets
  (`0x88ce4` / `0x88ce0`), `CYA_0` = `0x060711b2`, PL link rate = `0x00040036`, the
  `LINK_CONFIG_0[19:18]` rate field, and `0x88610` = `0x00001001`.

The Gen3 retrain itself is still the existing config-space `LNKCTL2` + Retrain-Link loop,
which falls back to Gen2 unchanged if Gen3 does not hold. The register order is a port of
the validated Gen3/Gen4 bring-up in [`Flun/gpu-unlock`](https://github.com/Flun/gpu-unlock)
`kernel/gpu_unlock/gen4.c`; Gen4 (`16 GT/s`) and its AMD-root-port step-up are omitted
because the Intel Xeon E5 v4 root ports used here cap the link at Gen3 (`8 GT/s`), so Gen3
is the realistic ceiling even on a card whose fuses report Gen4 in `LNKCAP2`. Encoding
gotcha: `LINK_CONFIG_0[19:18]` is reverse encoded (0=Gen4 … 3=Gen1) while `LNKCTL2` target
speed and `PL_LINK_RATE[19:16]` are forward encoded (1=Gen1 … 4=Gen4).

Everything here is BAR0 / PCIe config-space at driver post-init; no fuse is burned, so Gen3
needs no re-glitch on a card already unlocked for it.

The 80GB memory profile above has no equivalent check: the installer does not read the FBP floorsweeping fuses, so it relies on an explicit opt-in (`--profile=8gb80` plus `CMPUNLOCKER_CONFIRM_EXPERIMENTAL_80GB=1`) instead of a hardware read.
