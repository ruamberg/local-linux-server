# Ubuntu Installation — Step-by-Step

Standalone guide to install **Ubuntu Server 24.04 LTS** on the MacBook Pro 13" 2017 (**A1708**), from a running macOS machine to a bootable, hardened server. This is the *only* document you need for the install; everything else (`README.md`, `TASKS.md`) builds on this.

> **Why this is simple:** the A1708 has **no Apple T2 chip** (2017 model). The SSD is a standard NVMe drive visible to stock Linux, and there is no Touch Bar. Plain, unmodified Ubuntu installs directly — **no t2linux kernel, no Secure Boot dance**.

---

## 0. Hardware reality check (do before wiping macOS)

| Check | Command (in macOS Terminal) | Good result |
|-------|-----------------------------|-------------|
| Model | `system_profiler SPHardwareDataType` | Model Identifier `MacBookPro14,1` |
| SSD health | `system_profiler SPStorageDataType` | 128 GB, no SMART errors |
| macOS version | `sw_vers` | expect 13.7.8 (Ventura) — the last macOS for this model |
| RAM | `system_profiler SPHardwareDataType` | 8 GB |

**Firmware note:** macOS **13.7.8 (Ventura)** is the *final* macOS release for the A1708, so the firmware on this machine is already the newest it will ever get — nothing to update before wiping. The `sw_vers` check just confirms you're on it.

**Two things to resolve now:**

1. **SSD health — the real risk.** The 2017–2018 13" MBP has a known issue where the SSD can fail (especially tied to sleep/wake). A 24/7 server avoids sleep, but a failing SSD is fatal here. If `SPStorageDataType` or Disk Utility shows SMART warnings/errors, replace/upgrade the drive before you invest in the install.

2. **Battery.** A swollen battery in a 24/7 machine is a fire hazard. Visually inspect: if the case bulges or the trackpad feels raised, replace the battery first.

---

## 1. Gather what you need

- **USB flash drive** (≥ 8 GB) — this will be wiped and rewritten.
- **USB-C Ethernet adapter** — *strongly recommended*. This model's Broadcom Wi-Fi can be flaky on Linux and may need firmware; wired Ethernet is the reliable path for a server.
- The macOS you're booted into now (to download + write the ISO).

---

## 2. Decide: single-boot or dual-boot?

- **Single-boot (recommended for a dedicated server):** wipe macOS entirely, give the whole 128 GB disk to Linux. Simpler, maximal space.
- **Dual-boot:** keep macOS alongside Linux. Only worth it if you might revert. Requires partitioning with Disk Utility first (see step below) and careful manual partitioning later.

> For a dedicated 24/7 server, **single-boot is the right call.** Everything below assumes single-boot; the dual-boot steps are noted inline where they differ.

### (Dual-boot only) Partition in macOS first

In macOS **Disk Utility**:
1. Select the internal volume → **Partition**.
2. Press **+** → **Add Partition** (not "Add Volume").
3. Name it (e.g. `Linux`), pick a simple format (exFAT), set the size.
4. Apply. You'll erase this partition during the Linux install.

---

## 3. Download Ubuntu Server 24.04 LTS

**Official source** (plain, unmodified image — this is correct for a no-T2 2017 Mac):

- Ubuntu Server 24.04 LTS: `https://releases.ubuntu.com/24.04/`
  - Current as of this writing: `https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso` (3.8 GB)
  - ⚠️ Point releases bump (`.3`, `.4`, `.5`, …). **Open the listing and use the newest `ubuntu-24.04.X-live-server-amd64.iso`**, not a stale filename.

> **Do not** download a "t2linux" or "T2" ISO — that is for 2018-and-newer T2 machines only, **not** this one.

### Verify the download (checksum — do this)

```sh
# 1. Download the ISO and its checksum file into the same directory
curl -O https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso
curl -O https://releases.ubuntu.com/24.04/SHA256SUMS

# 2. Verify the ISO matches
shasum -a 256 ubuntu-24.04.5-live-server-amd64.iso
# Compare the output to the matching line in SHA256SUMS (same filename).
```

A mismatch means a corrupted or tampered download — do **not** proceed.

---

## 4. Write the ISO to the USB drive

**Recommended:** use a cross-platform flashing tool to avoid a wrong-device mistake:
- **balenaEtcher** (admite analytics; use offline if you care)
- **USBImager**

**Or use `dd` in macOS Terminal** (exact, no extra tool):

```sh
# 1. List disks to find the USB drive's identifier
diskutil list
#   The USB appears as an "external, physical" disk, e.g. /dev/disk2
#   ⚠️ Confirm the ID carefully — writing to the wrong disk destroys data.

# 2. Unmount it
sudo diskutil unmountDisk /dev/disk2

# 3. Write the ISO (use rdisk for speed)
sudo dd if=/path/to/ubuntu-24.04.5-live-server-amd64.iso of=/dev/rdisk2 bs=1m

# 4. (Optional) watch progress — press control-T
```

> ⚠️ **Double-check `/dev/disk2` is really the USB drive.** Get this wrong and you can overwrite your Mac's internal disk during `dd`. If unsure, use Etcher/USBImager, which show device names.

---

## 5. Boot from the USB installer

1. Insert the USB drive.
2. Reboot the Mac and immediately **press and hold the `Option` (⌥) key**.
3. In the Startup Manager, select the **orange "EFI Boot"** entry (with the arrow keys + Enter). If two appear, try the right-most one first.

> No Secure Boot settings to change — the A1708 is a **pre-T2** model with no Startup Security Utility at all, so there's nothing to disable. If you see "A software update is required to use this startup disk," reselect the other EFI entry; this is a partition-format quirk, **not** a Secure Boot problem.

---

## 6. Install Ubuntu Server

The **"Ubuntu Server (minimized)"** option is ideal for a lean 8 GB server.

Key prompts to get right:

| Prompt | Recommended choice |
|--------|--------------------|
| Language / Keyboard | your preference |
| Install type | **Ubuntu Server (minimized)** |
| Network | select the **Ethernet** interface if wired; else Wi-Fi (see §9) |
| Storage / Guided storage | **Use entire disk** (single-boot) — this wipes macOS |
| Storage configuration | confirm the whole internal NVMe is selected |
| Profile | name the server (e.g. `linux-server`), set hostname + user |
| **OpenSSH server** | ✅ **check "Install OpenSSH server"** (this is your only login path) |
| Snap packages | **skip** all snap choices for now (lean server) |

### Partition layout (single-boot, simplest correct setup)

The guided "use entire disk" should produce roughly:

```
/boot/efi   ~512 MB   EFI System Partition   → mounts at /boot/efi
/           remaining   ext4 (XFS optional)  → root
```

> For a dedicated server, a **2 GB swap** is enough on an 8 GB box; the guided partitioner sets a reasonable swap automatically. If the installer added LVM and you don't want it, choose the plain "use entire disk" non-LVM option for simplicity.

---

## 7. First login & immediate verification

After reboot, log in over SSH (or the console):

```sh
# From your control machine, find the new server's IP (on the router, or on the console):
ip a
# then SSH in using the user/ip you set during install
ssh youruser@<server-ip>
```

Run these verifications — every one should pass:

```sh
# 1. Ubuntu version — must be 24.04 "Noble"
cat /etc/os-release | grep VERSION

# 2. Kernel boots and is a server build
uname -a

# 3. The internal SSD is present and sized ~128 GB
lsblk
#    look for nvme0n1 with a 128G size

# 4. Root filesystem mounts correctly
df -h /

# 5. RAM is 8 GB (or as expected)
free -h

# 6. CPU model (should be Core i5 dual-core)
lscpu | grep "Model name"

# 7. SSH server is running
systemctl is-active ssh

# 8. Time is syncing (NTP)
timedatectl status

# 9. No T2 surprises — confirm there's no touchbar/bce device (expected absent on A1708)
ls /dev | grep -i apple || echo "no apple devices (expected)"
```

---

## 8. Immediate hardening (right after first login, before anything else)

These are quick wins that lock the box down early. They parallel what the Ansible `base` role will formalize later.

```sh
# A. Update everything
sudo apt update && sudo apt full-upgrade -y

# B. Enable automated security updates
sudo apt install unattended-upgrades -y
sudo dpkg-reconfigure --priority=low unattended-upgrades
#   confirm the dialog is Yes

# C. Harden SSH — key-only, no root login
# ⚠️ Do this ONLY after you've confirmed you can log in with a public key (ssh-copy-id first).
#   (from your Mac:  ssh-copy-id youruser@<server-ip>)

# The sed below is NOT enough on Ubuntu Server — cloud-init writes a drop-in that
# re-enables password auth. See the "Known gotcha" note after this block.
# The reliable method is a drop-in named 00-* (sorts BEFORE 50-cloud-init.conf,
# and sshd keeps the FIRST value it reads) that sets all three to `no`:
sudo vi /etc/ssh/sshd_config.d/00-hardening.conf
#   (press i, then type:)
#   PasswordAuthentication no
#   PermitRootLogin no
#   KbdInteractiveAuthentication no
#   (then Esc, :wq, Enter)

sudo systemctl restart ssh

# Verify the *effective* config (must show `no` for password + kbdinteractive):
sudo sshd -T | grep -Ei 'passwordauthentication|kbdinteractiveauthentication'

# D. Set the timezone (this server uses UTC+1 fixed, no DST)
sudo timedatectl set-timezone Etc/GMT-1
#   (verify with: timedatectl)

# E. Install the base firewall (configured in the next phase; not enabled yet)
sudo apt install ufw -y
```

### Known gotcha — SSH password auth "comes back"

On Ubuntu Server (especially the minimized/cloud image), **cloud-init writes `/etc/ssh/sshd_config.d/50-cloud-init.conf` containing `PasswordAuthentication yes`**. Because `sshd_config.d/*.conf` (`50-cloud-init.conf`) sort before a `99-*.conf` drop-in and the **first** match wins for this option, cloud-init's `yes` silently overrides your `no` — even though `sshd_config` and your drop-in both say `no`.

**Symptoms:** `grep PasswordAuthentication /etc/ssh/sshd_config` shows `no`, but `ssh ... -o PreferredAuthentications=password` still succeeds.

**The tell:** `sudo sshd -T | grep passwordauthentication` reports `yes`. `sshd -T` shows the *effective* merged config; trust it over what's written in any single file.

**Fix:** name your drop-in `00-hardening.conf` (as in step C above) so it is read *before* `50-cloud-init.conf` and wins. Then `systemctl restart ssh` and re-verify with `sshd -T`. (Editing `50-cloud-init.conf` also works, but cloud-init may rewrite it; the Ansible `base` role uses the `00-` drop-in.)

---

## 9. Wi-Fi (optional — only if you're not using Ethernet)

The A1708's Broadcom Wi-Fi typically needs firmware on Linux. After install, if you want Wi-Fi:

```sh
# Enable the installer's restricted/partner repos temporarily, or install firmware directly:
sudo apt update
# Try the common Broadcom firmware driver:
sudo apt install broadcom-sta-dkms -y     # the 'wl' driver, covers many Apple Broadcom chips

# Or the older chipset driver if that fails:
sudo apt install b43-fwcutter firmware-b43-installer -y

# Reboot and verify a wireless interface appears:
ip a        # look for wlan0 / wlp* interface
```

> **Recommendation:** just use the **Ethernet adapter**. It's more reliable for a server and avoids the firmware guessing game entirely.

---

## 10. Success criteria (install is "done" when...)

- [ ] `cat /etc/os-release` shows Ubuntu 24.04
- [ ] `lsblk` shows the ~128 GB NVMe mounted at `/`
- [ ] `free -h` shows ~8 GB
- [ ] SSH login works (key-only, no password, no root)
- [ ] `systemctl is-active ssh` → `active`
- [ ] `timedatectl` shows correct time + "synchronized: yes"
- [ ] `unattended-upgrades` enabled
- [ ] Ethernet (or Wi-Fi) confirmed working

When all of the above pass, proceed to `TASKS.md` Phase 2 (toolchain + Ansible host provisioning).

---

## Troubleshooting quick reference

| Symptom | Cause / fix |
|---------|-------------|
| "A software update is required to use this startup disk" | Select the *other* EFI entry; not a Secure Boot issue |
| USB not showing in Startup Manager | Re-write the ISO; try a different port/USB; use Etcher |
| ISO checksum mismatch | Redownload; corrupted transfer |
| Black screen on boot | Try booting with the kernel param `nomodeset` (edit GRUB entry with `e`) — rare on Intel-only machines |
| No network after install (Wi-Fi) | Use Ethernet adapter; or install `broadcom-sta-dkms` (§9) |
| Installer wiped wrong disk | Recover — stop and restore from the USB/macOS if kept |

---

## References (authoritative links)

- Ubuntu Server downloads: `https://releases.ubuntu.com/24.04/`
- Ubuntu Server install guide: `https://ubuntu.com/server/docs/install/step-by-step`
- Apple model identification (A1708): `https://support.apple.com/en-us/116943`
- t2linux wiki (for **2018+ T2 machines only** — not this one): `https://wiki.t2linux.org/`
