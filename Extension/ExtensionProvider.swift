//
//  ExtensionProvider.swift
//  Extension
//
//  Created by noppe on 2023/01/12.
//

import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreMediaIO
import Defaults
import Foundation
import IOKit.audio
import Shared
import os.log

let kFrameRate: Int = 30
let kOutputWidth: Int32 = 1920
let kOutputHeight: Int32 = 1080

// MARK: -

class ExtensionDeviceSource: NSObject, CMIOExtensionDeviceSource {

  private(set) var device: CMIOExtensionDevice!

  private var _streamSource: ExtensionStreamSource!

  private var _videoDescription: CMFormatDescription!

  private var _bufferPool: CVPixelBufferPool!

  var filter: Filter = .none

  var orientation: Orientation = .rotate180

  let ciContext = CIContext()

  /// When true, colour filters are skipped. Orientation is ALWAYS applied.
  var isBypass: Bool = false

  /// Camera uniqueID chosen in the app; `noneDeviceID` means auto-pick.
  var selectedDeviceID: String = noneDeviceID

  var input: AVCaptureDeviceInput? = nil {
    didSet {
      session.beginConfiguration()
      if let oldValue = oldValue {
        session.removeInput(oldValue)
      }
      if let newValue = input, session.canAddInput(newValue) {
        session.addInput(newValue)
      }
      if session.canSetSessionPreset(.hd1920x1080) {
        session.sessionPreset = .hd1920x1080
      }
      session.commitConfiguration()
    }
  }

  private func physicalDevices() -> [AVCaptureDevice] {
    let discoverySession = AVCaptureDevice.DiscoverySession(
      deviceTypes: [.builtInWideAngleCamera, .externalUnknown, .deskViewCamera],
      mediaType: .video,
      position: .unspecified
    )
    return discoverySession.devices.filter { $0.modelID != extensionCameraModelID }
  }

  /// Explicit choice from the app wins; otherwise prefer the C922, then any external camera.
  func resolveCaptureDevice() -> AVCaptureDevice? {
    let devices = physicalDevices()
    if let chosen = devices.first(where: { $0.uniqueID == selectedDeviceID }) {
      return chosen
    }
    return devices.first(where: { $0.localizedName.contains(preferredCameraNameHint) })
      ?? devices.first(where: { $0.deviceType == .externalUnknown })
  }

  func refreshInput() {
    guard let device = resolveCaptureDevice() else {
      os_log(.error, "FlipCam: no physical camera found")
      return
    }
    if input?.device.uniqueID == device.uniqueID { return }
    do {
      input = try AVCaptureDeviceInput(device: device)
      os_log(.info, "FlipCam: using camera %{public}@", device.localizedName)
    } catch {
      os_log(.error, "FlipCam: cannot open camera: %{public}@", error.localizedDescription)
    }
  }

  lazy var output: AVCaptureVideoDataOutput = {
    let output = AVCaptureVideoDataOutput()
    output.videoSettings = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: .main)
    session.beginConfiguration()
    session.addOutput(output)
    session.commitConfiguration()
    return output
  }()

  let session: AVCaptureSession = AVCaptureSession()

  init(localizedName: String) {

    super.init()
    let deviceID = UUID(uuidString: "6F1D2B7A-3C4E-4F5A-9B8C-0D1E2F3A4B5C")!  // stable so apps remember the camera
    self.device = CMIOExtensionDevice(
      localizedName: localizedName, deviceID: deviceID, legacyDeviceID: nil, source: self)

    let dims = CMVideoDimensions(width: kOutputWidth, height: kOutputHeight)
    CMVideoFormatDescriptionCreate(
      allocator: kCFAllocatorDefault, codecType: kCVPixelFormatType_32BGRA, width: dims.width,
      height: dims.height, extensions: nil, formatDescriptionOut: &_videoDescription)

    let pixelBufferAttributes: NSDictionary = [
      kCVPixelBufferWidthKey: dims.width,
      kCVPixelBufferHeightKey: dims.height,
      kCVPixelBufferPixelFormatTypeKey: _videoDescription.mediaSubType,
      kCVPixelBufferIOSurfacePropertiesKey: [:],
    ]
    CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, pixelBufferAttributes, &_bufferPool)

    let videoStreamFormat = CMIOExtensionStreamFormat.init(
      formatDescription: _videoDescription,
      maxFrameDuration: CMTime(value: 1, timescale: Int32(kFrameRate)),
      minFrameDuration: CMTime(value: 1, timescale: Int32(kFrameRate)), validFrameDurations: nil)

    let videoID = UUID(uuidString: "A1B2C3D4-E5F6-4789-8ABC-DEF012345678")!
    _streamSource = ExtensionStreamSource(
      localizedName: "\(virtualCameraName).Video", streamID: videoID,
      streamFormat: videoStreamFormat,
      device: device)
    do {
      try device.addStream(_streamSource.stream)
    } catch let error {
      fatalError("Failed to add stream: \(error.localizedDescription)")
    }

    _ = output
    observeSettings()
  }

  func observeSettings() {
    Task { @MainActor in
      for await isBypass in Defaults.updates(.isBypass) {
        self.isBypass = isBypass
      }
    }
    Task { @MainActor in
      for await uniqID in Defaults.updates(.deviceID) {
        self.selectedDeviceID = uniqID
        self.refreshInput()
      }
    }
    Task { @MainActor in
      for await filter in Defaults.updates(.filter) {
        self.filter = filter
      }
    }
    Task { @MainActor in
      for await orientation in Defaults.updates(.orientation) {
        self.orientation = orientation
      }
    }
  }

  var availableProperties: Set<CMIOExtensionProperty> {

    return [.deviceTransportType, .deviceModel]
  }

  func deviceProperties(forProperties properties: Set<CMIOExtensionProperty>) throws
    -> CMIOExtensionDeviceProperties
  {

    let deviceProperties = CMIOExtensionDeviceProperties(dictionary: [:])
    if properties.contains(.deviceTransportType) {
      deviceProperties.transportType = kIOAudioDeviceTransportTypeVirtual
    }
    if properties.contains(.deviceModel) {
      deviceProperties.model = extensionCameraModelID
    }

    return deviceProperties
  }

  func setDeviceProperties(_ deviceProperties: CMIOExtensionDeviceProperties) throws {

    // Handle settable properties here.
  }

  func startStreaming() {
    DispatchQueue.main.async {
      // Camera may have been plugged in after the extension launched.
      self.refreshInput()
      self.session.startRunning()
    }
  }

  func stopStreaming() {
    DispatchQueue.main.async {
      self.session.stopRunning()
    }
  }

  /// Orients/filters `source`, scales it to the advertised output size and renders
  /// into a fresh pool buffer (never in place: a rotation reading and writing the
  /// same buffer tears).
  func process(_ source: CVImageBuffer) -> CVPixelBuffer? {
    var image = orientation.apply(to: CIImage(cvImageBuffer: source))
    if !isBypass, let filtered = filter.apply(to: image) {
      image = filtered.cropped(to: image.extent)
    }
    let sx = CGFloat(kOutputWidth) / image.extent.width
    let sy = CGFloat(kOutputHeight) / image.extent.height
    if sx != 1 || sy != 1 {
      image = image.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
    }
    var out: CVPixelBuffer?
    guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, _bufferPool, &out) == kCVReturnSuccess,
      let out
    else { return nil }
    ciContext.render(image, to: out)
    return out
  }
}

extension ExtensionDeviceSource: AVCaptureVideoDataOutputSampleBufferDelegate {
  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard let source = sampleBuffer.imageBuffer, let pixelBuffer = process(source) else { return }

    var timing = CMSampleTimingInfo()
    CMSampleBufferGetSampleTimingInfo(sampleBuffer, at: 0, timingInfoOut: &timing)

    var format: CMFormatDescription?
    CMVideoFormatDescriptionCreateForImageBuffer(
      allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescriptionOut: &format)
    guard let format else { return }

    var outBuffer: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(
      allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescription: format,
      sampleTiming: &timing, sampleBufferOut: &outBuffer)
    guard let outBuffer else { return }

    let pts = timing.presentationTimeStamp
    let hostNanos = pts.isValid ? UInt64(max(0, CMTimeGetSeconds(pts)) * Double(NSEC_PER_SEC)) : 0
    _streamSource.stream.send(outBuffer, discontinuity: [], hostTimeInNanoseconds: hostNanos)
  }

  func captureOutput(
    _ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    // Dropped frames are simply skipped; the next good frame follows.
  }
}

// MARK: -

class ExtensionStreamSource: NSObject, CMIOExtensionStreamSource {

  private(set) var stream: CMIOExtensionStream!

  let device: CMIOExtensionDevice

  private let _streamFormat: CMIOExtensionStreamFormat

  init(
    localizedName: String, streamID: UUID, streamFormat: CMIOExtensionStreamFormat,
    device: CMIOExtensionDevice
  ) {

    self.device = device
    self._streamFormat = streamFormat
    super.init()
    self.stream = CMIOExtensionStream(
      localizedName: localizedName, streamID: streamID, direction: .source, clockType: .hostTime,
      source: self)
  }

  var formats: [CMIOExtensionStreamFormat] {

    return [_streamFormat]
  }

  var activeFormatIndex: Int = 0 {

    didSet {
      if activeFormatIndex >= 1 {
        os_log(.error, "Invalid index")
      }
    }
  }

  var availableProperties: Set<CMIOExtensionProperty> {

    return [.streamActiveFormatIndex, .streamFrameDuration]
  }

  func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws
    -> CMIOExtensionStreamProperties
  {

    let streamProperties = CMIOExtensionStreamProperties(dictionary: [:])
    if properties.contains(.streamActiveFormatIndex) {
      streamProperties.activeFormatIndex = 0
    }
    if properties.contains(.streamFrameDuration) {
      let frameDuration = CMTime(value: 1, timescale: Int32(kFrameRate))
      streamProperties.frameDuration = frameDuration
    }

    return streamProperties
  }

  func setStreamProperties(_ streamProperties: CMIOExtensionStreamProperties) throws {

    if let activeFormatIndex = streamProperties.activeFormatIndex {
      self.activeFormatIndex = activeFormatIndex
    }
  }

  func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool {

    // An opportunity to inspect the client info and decide if it should be allowed to start the stream.
    return true
  }

  func startStream() throws {

    guard let deviceSource = device.source as? ExtensionDeviceSource else {
      fatalError("Unexpected source type \(String(describing: device.source))")
    }
    deviceSource.startStreaming()
  }

  func stopStream() throws {

    guard let deviceSource = device.source as? ExtensionDeviceSource else {
      fatalError("Unexpected source type \(String(describing: device.source))")
    }
    deviceSource.stopStreaming()
  }
}

// MARK: -

class ExtensionProviderSource: NSObject, CMIOExtensionProviderSource {

  private(set) var provider: CMIOExtensionProvider!

  private var deviceSource: ExtensionDeviceSource!

  // CMIOExtensionProviderSource protocol methods (all are required)

  init(clientQueue: DispatchQueue?) {

    super.init()

    provider = CMIOExtensionProvider(source: self, clientQueue: clientQueue)
    deviceSource = ExtensionDeviceSource(localizedName: virtualCameraName)

    do {
      try provider.addDevice(deviceSource.device)
    } catch let error {
      fatalError("Failed to add device: \(error.localizedDescription)")
    }
  }

  func connect(to client: CMIOExtensionClient) throws {

    // Handle client connect
  }

  func disconnect(from client: CMIOExtensionClient) {

    // Handle client disconnect
  }

  var availableProperties: Set<CMIOExtensionProperty> {

    // See full list of CMIOExtensionProperty choices in CMIOExtensionProperties.h
    return [.providerManufacturer]
  }

  func providerProperties(forProperties properties: Set<CMIOExtensionProperty>) throws
    -> CMIOExtensionProviderProperties
  {

    let providerProperties = CMIOExtensionProviderProperties(dictionary: [:])
    if properties.contains(.providerManufacturer) {
      providerProperties.manufacturer = "FlipCam"
    }
    return providerProperties
  }

  func setProviderProperties(_ providerProperties: CMIOExtensionProviderProperties) throws {

    // Handle settable properties here.
  }
}
