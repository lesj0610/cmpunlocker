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
- **nvidia-open 610.xx.xx+ already installed** (libs + firmware)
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

## Fork note: PCIe Gen2/Gen3 fuse-gated retrain

The CMP 170HX ships locked to Gen1 link speed. `pcie-gen2.patch` and `pcie-gen2-probe-retrain.patch` reprogram the PHY (`NV_XP_PL_LINK_CONFIG_0`, LTSSM target rate, upstream-bridge `LNKCTL2`/`LNKCTL`) and force a retrain after the driver is up.

Unlike the 8GB→80GB memory-geometry unlock above, PCIe link speed on this card has a real, publicly-documented hardware ceiling: `OPT_DISABLE_GEN3_SPEED` at BAR0 offset `0x820250`. The retrain code reads that fuse bit, clamps against `LINK_CAP` (`0x88084`), and only ever requests a speed the PHY has told it is legal:

- Fuse **clear** → target Gen3, falling back to Gen2 then Gen1 if the LTSSM doesn't actually train up (verified via `PCI_EXP_LNKSTA_CLS` after each attempt, not assumed).
- Fuse **set** (the factory state on every 170HX) → Gen2 is the ceiling; Gen3 is never requested.

This is the same *kind* of safety gate the 80GB memory profile above would need — "read a hardware signal, only act within what it allows" — and it's possible here because `OPT_DISABLE_GEN3_SPEED`'s address and meaning are known. The equivalent memory-geometry fuse (the FBPA row/bank/column width straps) has no such public definition, which is why the 80GB profile uses a software opt-in gate instead of a hardware-read one.
