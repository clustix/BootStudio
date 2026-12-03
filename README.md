<div align="center">

# Boot Studio

**Turn your favorite video into an Android boot animation.**

![Version](https://img.shields.io/badge/version-1.0.0-C9C2FF?style=for-the-badge)
![Android](https://img.shields.io/badge/Android-10%2B-3DDC84?style=for-the-badge&logo=android&logoColor=white)
![ARM64](https://img.shields.io/badge/ARM64-9FA8DA?style=for-the-badge)
![Author](https://img.shields.io/badge/by-clustix-B8C4FF?style=for-the-badge)

**KernelSU · ReSukiSU · APatch · Magisk¹**

</div>

## Features

- Dark **MD3-inspired WebUI** with video preview.
- Trim clips using sliders or exact timestamps.
- **24 / 30 / 60 FPS** and **50% / 75% / 100%** resolution.
- Loop the entire clip or use a one-time intro with a looping tail.
- Automatic screen detection and **English / Russian** language selection.
- Live logs, original animation backup, and restore.
- Static **FFmpeg & Info-ZIP included**.

## Installation

1. Download the module ZIP from **Releases**.
2. Install it through your root manager.
3. Open the WebUI, choose a video, trim it, and tap **Create animation**.
4. **Reboot** to apply.

> KSU-based setups require a working mounting backend. The installer detects popular backends and offers to download **Magic Mount RS from GitHub** if one is missing. **Volume Up:** download · **Volume Down:** skip · **Power:** confirm. Install the downloaded ZIP separately.

¹ Magisk requires an external compatible WebUI host, such as MMRL / WebUI X.

## Limits

**Android 10+ · ARM64 · Source ≤512 MiB · Selected clip ≤120 seconds**

Supports standard AOSP ZIP boot animations at the system/product paths handled by the module. OEM formats and APEX animation replacement are not supported in this version.

## Build

```bash
python3 build.py
```

## Credits

Created by **clustix**. Powered by [FFmpeg](https://ffmpeg.org/), [Info-ZIP](https://infozip.sourceforge.net/), and the [KernelSU WebUI](https://kernelsu.org/guide/module-webui.html).

Third-party license notices and binary provenance are included in [`licenses/`](licenses/) and [`bin/`](bin/).
