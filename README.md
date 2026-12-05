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

8GB cards (`10de:20c2`) share the same PCI device ID with the proven 64GB
unlock, so there is no build-time or PCI-ID signal to tell an 80GB target
apart from the regular one. `--profile=8gb80` builds the exact same module as
`--profile=8gb` — CFG1/LMR (the real FBPA memory-density config) are left at
the already-proven 64GB values, and only the *reported* FB size can grow to
80GB, gated behind an explicit runtime opt-in:

```bash
sudo CMPUNLOCKER_CONFIRM_EXPERIMENTAL_80GB=1 ./install.sh --profile=8gb80
```

The installer refuses to run without that environment variable, and refuses
`--profile=8gb80` outright on anything other than an 8GB-only inventory. Even
after installing, the card still boots at 64GB by default — 80GB only
activates if you *also* pass, at modprobe time:

```
NVreg_RegistryDwords="RmCmpUnlocker170hxForce80gb=1"
```

(e.g. via `options nvidia NVreg_RegistryDwords="RmCmpUnlocker170hxForce80gb=1"`
in `/etc/modprobe.d/`, or as a `modprobe` argument).

**This is unvalidated on real hardware.** Upstream never finished its own
80GB attempt for this die (the `80` / `80-new` branches target the 10GB die
and were abandoned mid-way, with no confirmed-working CFG1/LMR pair), and
there is no public register definition for the FBPA row/bank/column fields
that would let this be gated by a hardware fuse read the way the Gen2/Gen3
and ECC unlocks are. If the memory controller cannot actually address past
64GiB, accesses past that point will silently alias back into the real
64GiB range instead of erroring — **data corruption, not a crash.** Use only
if you can tolerate and detect that failure mode yourself (e.g. a scratch
workload you can checksum, not anything you depend on).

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
    <td>Memory geometry (64GB on 8GB cards, 40GB on 10GB cards)</td>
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

The CMP 170HX ships locked to Gen1 link speed. `pcie-gen2.patch` and `pcie-gen2-probe-retrain.patch` reprogram the PHY (`NV_XP_PL_LINK_CONFIG_0`, LTSSM target rate, upstream-bridge `LNKCTL2`/`LNKCTL`) and force a retrain after the driver is up.

Unlike the 8GB→80GB memory-geometry unlock above, PCIe link speed on this card has a real, publicly-documented hardware ceiling: `OPT_DISABLE_GEN3_SPEED` at BAR0 offset `0x820250`. The retrain code reads that fuse bit, clamps against `LINK_CAP` (`0x88084`), and only ever requests a speed the PHY has told it is legal:

- Fuse **clear** → target Gen3, falling back to Gen2 then Gen1 if the LTSSM doesn't actually train up (verified via `PCI_EXP_LNKSTA_CLS` after each attempt, not assumed).
- Fuse **set** (the factory state on every 170HX) → Gen2 is the ceiling; Gen3 is never requested.

This is the same *kind* of safety gate the 80GB memory profile above would need — "read a hardware signal, only act within what it allows" — and it's possible here because `OPT_DISABLE_GEN3_SPEED`'s address and meaning are known. The equivalent memory-geometry fuse (the FBPA row/bank/column width straps) has no such public definition, which is why the 80GB profile uses a software opt-in gate instead of a hardware-read one.
