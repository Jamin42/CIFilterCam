# FlipCam (fork of CIFilterCam)

A macOS camera extension that exposes your webcam as a virtual camera named **FlipCam**,
**rotated 180° by default**, for webcams mounted upside down (e.g. a Logitech C922
hanging from a monitor bezel). Flip horizontal / vertical and the original CoreImage
filters are still available.

Works with no app running: the extension opens the physical camera itself, only while an
app (Teams, FaceTime, a browser) is using FlipCam.

## Setup

```sh
make configure TEAM_ID=<your 10-char team id> PREFIX=com.yourname
make install        # Release build -> /Applications -> opens the app
```

1. In the app, click **Install Extension** and approve it when macOS asks
   (System Settings > General > Login Items & Extensions > Camera Extensions).
2. Plug in the webcam. FlipCam auto-picks a camera whose name contains `C922`, otherwise
   the first external camera. Override in **Show camera control**.
3. In Teams: quit with Cmd+Q, reopen, Settings > Devices > Camera > **FlipCam**.

## Pitfalls

- Teams/FaceTime mirror *your own* preview. Others see it the right way round.
- After rebuilding, click Install Extension again so the new version replaces the old one.
- On an MDM/Intune-managed Mac, allow your Team ID for system extensions.
- `make logs` streams the extension's log lines.

---

Original README:

# CIFilterCam

WWDC22 Example app clone

![](https://github.com/noppefoxwolf/CIFilterCam/blob/main/.github/sample.png)

# See also

[Creating a camera extension with Core Media I/O](https://developer.apple.com/documentation/coremediaio/creating_a_camera_extension_with_core_media_i_o)

[https://developer.apple.com/wwdc22/10022](https://developer.apple.com/wwdc22/10022)
