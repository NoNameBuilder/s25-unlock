# Unlock the bootloader of a Galaxy S25 (SM-S931B) on One UI 9 (`S931BXXUCDZIF`)

This is an **SM-S931B adaptation** of [rabaimor/s24u-unlock](https://github.com/rabaimor/s24u-unlock). The method is the same: an older Samsung One UI 7 bootloader goes into `toolsfv`, a small partition the phone reads at every start. It still has Samsung's unlock screen, so the unlock itself is Samsung's own.

For this adaptation:

- **Current phone bootloader:** `S931BXXUCDZIF` (One UI 9, September 2026) — the bootloader the phone already has.
- **Donor bootloader:** `S931BXXS5AYG2` (One UI 7, July 2025) — the older bootloader `make-file.sh` turns into `toolsfv-S5AYG2.bin`.

> **Not hardware-tested on SM-S931B.** The original S24U method ran on an SM-S928B. This S931B adaptation was checked structurally (the S5AYG2 QcomBds `toolsfv` load path is present, the outer volume repacks cleanly, and the generated file hashes match), but nobody has booted this file on an S931B yet. Treat it as experimental until a real S931B run is reported.

**Switch automatic updates off before anything else:** Settings → Software update → Auto download over Wi-Fi; and Developer options → Automatic system updates.

## What it costs

- Everything on the phone is erased by the unlock in step 5.
- Knox's warranty bit turns to 1 for good with the first file Samsung didn't sign, and Samsung's payments and Secure Folder go with it. Samsung may refuse its warranty, and banking apps the phone.
- No Samsung updates afterwards. The phone says so itself at every start.
- **At one single moment the phone can die for good: the write in step 4.** If the phone hangs there, it has no Android and no Download mode, and only Samsung's service could help. The S24U file this is adapted from ran on one phone; this S931B file has not run on hardware.

## Can yours do it?

It must be an **SM-S931B** on **`S931BXXUCDZIF`** with root access. `phone.sh look` checks the model, bootloader and build exactly; if your phone is on another build, it will stop and say what it found. Do not edit the checks to force it through.

The donor must be **`S931BXXS5AYG2`**. The current `CZDIF` bootloader is intentionally rejected by `make-file.sh`; it is the bootloader the phone already has, not the older donor.

## Step 0. Current firmware and a way back

This adaptation targets a phone already on `S931BXXUCDZIF`; it does not include a full-firmware downgrade package and does not require one. Keep the full firmware package for your current build somewhere safe as the fallback, and remember that after the unlock you must never flash a Samsung `BL` file.

If you are on a different build, get that build's full firmware (AP + CP + CSC/HOME_CSC; not BL) before starting. Flashing a full stock package is the way back if the write or unlock does not go as planned. On Linux, `odin4` is commonly used; on Windows, Odin. Do not flash only a `BL` file.

Before Download mode:

1. Save what you want to keep off the phone: files, apps, sign-in codes. The unlock erases everything.
2. Take your Google and Samsung accounts off, or the setup after the unlock asks for them. Set the screen lock to None, or newer builds refuse Download mode with a blue screen `[Reboot Device - D2]`. Switch Auto Blocker off (Settings → Security and privacy), or Download mode takes nothing.
3. To enter Download mode: switch the phone off, hold both volume keys and plug in the cable until the warning screen shows, then press Volume up once, short.

## Step 1. On the computer

You need standard CLI tools (`unzip`, `tar`, `lz4`, `dd`, `sha256sum`, `cmp`), `adb` (`android-tools` on most Linux distributions, or Google's platform-tools), and the S5AYG2 BL package. On Debian/Ubuntu, `lz4` comes from the `lz4` package:

```sh
sh make-file.sh /path/to/BL_S931BXXS5AYG2_S931BXXS5AYG2_MQB98971087_REV00_user_low_ship_MULTI_CERT.tar.md5.zip
```

It must print:

```text
toolsfv-S5AYG2.bin: 766976 bytes
  sha256 4a8b142e4282e71847ceece702a87198a727a2c629e5ee8f22f9c5e56b469e69
  bytes that differ from Samsung's volume: 22 ...
  the packed part that holds the programs: Samsung's, byte for byte
```

It makes no other file. The current CZDIF package is rejected with a plain message.

Then, with the phone on the cable and "Allow USB debugging?" accepted:

```sh
adb push toolsfv-S5AYG2.bin /data/local/tmp/
adb push phone.sh /data/local/tmp/
```

## Step 2. Root

Any root that gives adb's shell (`uid 2000`, `com.android.shell`) root access is fine. Root methods for One UI 9 are outside this repo; use one you trust and that works offline. A restart takes temporary root away, so do steps 2 to 4 in one go.

Open a root shell:

```sh
adb shell
su
```

Type `id`: the answer must begin with `uid=0`. If it doesn't, stop and ask.

## Step 3. The switch

If "OEM unlocking" is hidden, the root shell can bring it back until the next restart:

```text
resetprop ro.boot.other.locked 0
resetprop ro.oem_unlock_supported 1
```

Close Settings by force and open Developer options: "OEM unlocking" must be there. Turn it on. Then `cmd persistent_data_block status` must print `OEM unlock state: true`. If either does not show, stop and ask; nothing is broken.

`phone.sh` keeps the original's `tail -c 1` check on `persistent`.

## Step 4. The write

First look, which changes nothing:

```text
sh /data/local/tmp/phone.sh look
```

Every line must say `ok` (the plain-file/sysfs skips only appear when testing on a computer), and the last line must say `look: 0 BAD`. A `BAD` line says what it got and what it wants; battery, file, switch, lock and Auto Blocker you can put right yourself. At any other `BAD` or skip, stop and ask. Nothing is written yet.

`look` checks:

- model `SM-S931B`, bootloader `S931BXXUCDZIF`, build `S931BXXUCDZIF`;
- `toolsfv` is a 2,097,152-byte block device named `toolsfv` and writable;
- the partition holds Samsung's own S931B `toolsfv` (first `590336` bytes SHA-256 `fb3e5e5e90a3617cc545008f6c2eab97792f06401bb7914065f51cb721513b4e`) or the new file already;
- `toolsfv-S5AYG2.bin` is 766,976 bytes with the pinned SHA-256;
- OEM byte `01`, Knox Guard `Completed`, battery over 60 %, screen lock None, Auto Blocker off, no waiting OTA.

The stock hash is from the CZDIF BL package's `quest.fv`, the 590,336-byte file Samsung flashes to `toolsfv`.

**The next command is the dangerous one.** It writes the older bootloader into `toolsfv`, a small partition the phone reads at its next start. Half a file there, or one that hangs, can leave a dead phone: once it has begun, no restart and no switching off before it says `WRITE GOOD`. If the unlock doesn't come afterwards, step 0's full firmware flash from Download mode is the way back (not tried from that state on an S931B).

```text
sh /data/local/tmp/phone.sh write
```

It looks once more, asks for the word `WRITE`, saves what is there, writes, and reads it back.

- `WRITE GOOD`, or `WRITE NOT NEEDED` if the file was in already: go on. The copy it speaks of comes to the computer, in a second window, with `adb pull /sdcard/toolsfv-before.bin`.
- `WRITE STOPPED`: it wrote nothing. The lines above say why.
- **Anything else, or no end at all: don't restart and don't switch off.** After a minute, open the root shell again and type `sh /data/local/tmp/phone.sh back`. At `BACK GOOD` all is as before, and you can start this step again. At anything else, leave it on and charging, and ask.

## Step 5. The unlock

This erases the phone.

1. Take the cable out and switch the phone off.
2. Hold both volume keys and plug the cable in, until the warning screen shows. It should now have one more line: "Volume up long press: Device unlock mode".
3. Let go, then hold Volume up for about 4 seconds, until the phone asks "Unlock bootloader?".
4. Press Volume up for yes, and leave the phone alone. It restarts, erases itself and starts as a new one.

## Step 6. The first start

Every start now warns that the phone is unlocked, says that it won't get software updates any more, and goes on after about 9 seconds. Switching both automatic updates off once more costs two taps, so do it anyway.

Developer options shows "OEM unlocking" greyed out, with "Bootloader is already unlocked". You are done.

## WHAT TO WATCH OUT FOR AFTERWARDS

After most unlocks you can flash whatever you like. **Here there is one thing you must never do: bring a newer bootloader back.**

Your phone stays unlocked only as long as the older bootloader lies in `toolsfv`. Once that is overwritten, the phone's own, newer bootloader starts again. By its code it locks the phone by itself and **erases everything on it**, and you'd have to start over. If what you flashed was December's or newer, it may not open again at all. (Read in the code. Nobody has tried it, and you don't want to be the first.)

- **Never flash a Samsung package with its `BL` file,** including the CZDIF package among them, and no zip or script that brings a bootloader along.
- **Never write to `toolsfv`** or to another partition of the bootloader. A broken file in `toolsfv` is worse than a lock: the phone doesn't start at all any more.
- **On Download mode's warning screen, press Volume up only short.** Held long, it offers to lock the phone, and that erases it too.
- After unlock, restore a stock ROM only with Odin/odin4 `AP` + `CP` + `CSC`/`HOME_CSC` — never `BL`.

Everything else is as free as on any unlocked phone: recoveries, kernels, root, whole systems. `boot`, `init_boot`, `vendor_boot`, `recovery`, `vbmeta`, `super` and the data don't touch the lock.

## If something else shows

| You see | What you do |
|---|---|
| In step 5, holding Volume up only ever leads to Download mode | The older bootloader said no. Stay there and do step 0 again, from its point 4 (not tried from there on an S931B). |
| Download mode by itself, no key held | The keys came too late. Hold Volume Down and Side until it goes black, then both volume keys at once, the cable in. |
| Black, and no phone on the cable | Try another cable and port, half an hour on a charger, then Volume Down and Side for 20 seconds. If it stays black, only Samsung's service could help. |
| A blue screen with `[Reboot Device - D2]` | A screen lock is set. Hold Volume Down and Side until the phone restarts, and set it to None. After the write it means that the file wasn't taken: ask. |
| After the unlock, the logo for over 10 minutes, or endless restarts | It is unlocked all the same. Download mode now takes a recovery or system of your own. Enter it with one short press of Volume up; a long one offers to lock, which erases. |
| Anything else | Leave the phone as it is, take a photo, and ask. |

## How it works

At every start the phone's boot code opens `toolsfv`, a partition for test tools, before it loads the bootloader. It checks the shape of what lies there, never who signed it, and starts a bootloader it finds in place of the phone's own. The binary version stands in the signed file around a bootloader, not in the part that goes in here, so an older one can run.

The file is **S5AYG2's** bootloader (One UI 7), which still leads to the unlock screen. `make-file.sh` changes 22 bytes of its packaging; the programs inside stay Samsung's, byte for byte.

- S5AYG2 ABL: 2,470,200 bytes, SHA-256 `b8c48e68f37ce3a1d33c28566d270ec4ddd41501b72538b4f8b43d72bfe03a36`
- Outer volume at `0x1000`: `0x259000` bytes, SHA-256 `a45650773a39962a3fd855a6d90dcff218a9cd8fd3ee9a393df9dd389dd2bec3`
- Repacked output: `toolsfv-S5AYG2.bin`, 766,976 bytes, SHA-256 `4a8b142e4282e71847ceece702a87198a727a2c629e5ee8f22f9c5e56b469e69`
- Fresh volume GUID: `5d1c3a52-7e0b-4c0e-9a41-2f6b8d93c417`

The current `CZDIF` One UI 9 bootloader is not used as the donor; it is the bootloader the phone already has.

## What nobody knows yet

- Whether the S931B boot chain accepts this S5AYG2 donor file. It has not been booted on S931B hardware.
- Whether the root/switch path and `resetprop` work on One UI 9 `CZDIF` exactly as on the older firmware.
- Whether flashing a full firmware package back from Download mode after this write recovers an S931B cleanly.
- Whether Knox Guard, Samsung's lock for unpaid phones, is still content after a firmware flash. `look` shows it before anything is written.

## Credits

Original method and guide: **rabaimor** ([s24u-unlock](https://github.com/rabaimor/s24u-unlock), CC-BY-4.0), with the credits listed in the original README (Claude Mythos, Claude Opus, GPT-6-Astra, Blackfrost-AI, keyarr, plomens, Llucs, and others). This folder is an SM-S931B adaptation using the S5AYG2 donor and CZDIF current bootloader; the method and code remain the original author's work under the same license.
