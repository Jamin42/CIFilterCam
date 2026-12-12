import Defaults
import Foundation

// Identifiers are rewritten by scripts/configure.sh (TEAM_ID / BUNDLE_PREFIX).
public let extensionBundleID: String = "com.jamin42.CIFilterCam.Extension"
public let extensionCameraModelID: String = "CIFilterCam Model"
public let noneDeviceID: String = "com.jamin42.none"

/// Name of the virtual camera as shown in Teams / FaceTime / browsers.
public let virtualCameraName: String = "FlipCam"

/// Substring used to auto-pick the physical camera when none is chosen in the app.
public let preferredCameraNameHint: String = "C922"

public let extensionDefaults = UserDefaults(suiteName: "MK63B8397M.com.jamin42.CIFilterCam")!

extension Defaults.Keys {
  public static let isBypass = Key<Bool>("isBypass", default: false, suite: extensionDefaults)
  public static let deviceID = Key<String>(
    "deviceID", default: noneDeviceID, suite: extensionDefaults)
  public static let filter = Key<Filter>("filter", default: .none, suite: extensionDefaults)
  // Default is rotate180 so the camera works upside down with zero configuration,
  // even if the app's settings never reach the extension.
  public static let orientation = Key<Orientation>(
    "orientation", default: .rotate180, suite: extensionDefaults)
}
