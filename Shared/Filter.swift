import CoreImage
import CoreImage.CIFilterBuiltins
import Defaults

/// Geometric correction applied to every frame before any colour filter.
///
/// Use `.rotate180` for a webcam that hangs upside down (e.g. a C922 clipped
/// under a monitor bezel). Flips are offered for mirror-mounted setups.
public enum Orientation: String, Defaults.Serializable, CaseIterable, Identifiable {
  public var id: String { rawValue }

  case none = "None"
  case rotate180 = "Rotate 180°"
  case flipHorizontal = "Flip horizontal"
  case flipVertical = "Flip vertical"

  /// Returns `image` re-oriented and translated back to a (0,0) origin.
  public func apply(to image: CIImage) -> CIImage {
    let oriented: CIImage
    switch self {
    case .none: return image
    case .rotate180: oriented = image.oriented(.down)
    case .flipHorizontal: oriented = image.oriented(.upMirrored)
    case .flipVertical: oriented = image.oriented(.downMirrored)
    }
    let origin = oriented.extent.origin
    return oriented.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
  }
}

public enum Filter: String, Defaults.Serializable, CaseIterable, Identifiable {
  public var id: String { rawValue }

  case none = "None"
  case colorMatrix = "Color Matrix"
  case photoEffectChrome = "Photo Effect Chrome"
  case photoEffectInstant = "Photo Effect Instant"
  case photoEffectNoir = "Photo Effect Noir"
  case sepiaTone = "Sepia Tone"
  case vignetteEffect = "Vignette Effect"
  case bumpDistortion = "Bump Distortion"
  case twirlDistortion = "Twirl Distortion"

  public func apply(to inputImage: CIImage) -> CIImage? {
    switch self {
    case .none:
      return inputImage
    case .colorMatrix:
      let filter = CIFilter.colorMatrix()
      filter.inputImage = inputImage
      return filter.outputImage
    case .photoEffectChrome:
      let filter = CIFilter.photoEffectChrome()
      filter.inputImage = inputImage
      return filter.outputImage
    case .photoEffectInstant:
      let filter = CIFilter.photoEffectInstant()
      filter.inputImage = inputImage
      return filter.outputImage
    case .photoEffectNoir:
      let filter = CIFilter.photoEffectNoir()
      filter.inputImage = inputImage
      return filter.outputImage
    case .sepiaTone:
      let filter = CIFilter.sepiaTone()
      filter.inputImage = inputImage
      return filter.outputImage
    case .vignetteEffect:
      let filter = CIFilter.vignetteEffect()
      filter.inputImage = inputImage
      return filter.outputImage
    case .bumpDistortion:
      let filter = CIFilter.bumpDistortion()
      filter.inputImage = inputImage
      return filter.outputImage
    case .twirlDistortion:
      let filter = CIFilter.twirlDistortion()
      filter.inputImage = inputImage
      return filter.outputImage
    }
  }
}
