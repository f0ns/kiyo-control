import Foundation

/// A supported camera model. All models use the same control ids. Only the USB ids and the
/// Processing Unit id differ (the Processing Unit id comes from the camera's UVC descriptors).
public struct KiyoDevice: Sendable, Equatable {
    public let name: String
    public let vendorID: UInt16
    public let productID: UInt16
    public let interface: UInt8
    public let processingUnit: UInt8
    /// True if we know the Razer extension unit commands (`RazerCommand`) for this camera.
    public let razerCommands: Bool
    /// Razer's firmware updater page (Windows only). Nil hides the firmware version and link in the
    /// app: only the Pro Ultra's is supported. The app itself never updates firmware.
    public let firmwareUpdater: URL?
    /// True if the camera can stream 4K. The "plug into USB 3 for 4K" hint only makes sense for these:
    /// the 1080p models lose nothing on USB 2, and the V2 X is a USB 2 device anyway.
    public let supports4K: Bool

    /// Without Razer's ISO and shutter commands, manual exposure uses the standard UVC exposure time and gain.
    public var exposureControls: [UVCControl] {
        razerCommands ? [] : [KiyoProUltra.exposureTime, KiyoProUltra.gain]
    }

    /// Every control used with this model.
    public var controls: [UVCControl] { KiyoProUltra.all + exposureControls }

    public init(name: String, vendorID: UInt16, productID: UInt16, interface: UInt8, processingUnit: UInt8,
                razerCommands: Bool, firmwareUpdater: URL?, supports4K: Bool = true) {
        self.name = name
        self.vendorID = vendorID
        self.productID = productID
        self.interface = interface
        self.processingUnit = processingUnit
        self.razerCommands = razerCommands
        self.firmwareUpdater = firmwareUpdater
        self.supports4K = supports4K
    }

    /// Kiyo Pro Ultra, USB 1532:0E08.
    public static let proUltra = KiyoDevice(
        name: "Kiyo Pro Ultra", vendorID: 0x1532, productID: 0x0E08, interface: 0,
        processingUnit: KiyoProUltra.pu, razerCommands: true,
        firmwareUpdater: URL(string: "https://mysupport.razer.com/app/answers/detail/a_id/9777"))

    /// Kiyo V2 Pro, USB 1532:0E0A. Its extension unit (GUID 455a4152-5f52-5355-4243-414d5f455854) is
    /// not documented, so the app only supports the standard UVC controls.
    public static let v2Pro = KiyoDevice(
        name: "Kiyo V2 Pro", vendorID: 0x1532, productID: 0x0E0A, interface: 0,
        processingUnit: 2, razerCommands: false, firmwareUpdater: nil)

    /// Kiyo V2, USB 1532:0E0B. Uses the same unit ids as the Pro Ultra and Kiyo Pro: Camera Terminal 1,
    /// Processing Unit 3, VideoControl interface 0. Its two extension units (GUIDs
    /// 2c49d16a-32b8-4485-3ea8-643a152362f2 and 23e49ed0-1178-4f31-ae52-d2fb8a8d3b48) are not documented
    /// for this model, so the app only supports the standard UVC controls.
    public static let v2 = KiyoDevice(
        name: "Kiyo V2", vendorID: 0x1532, productID: 0x0E0B, interface: 0,
        processingUnit: 3, razerCommands: false, firmwareUpdater: nil)

    /// Kiyo V2 X, USB 1532:0E0C. Same unit layout as the V2 Pro (Camera Terminal 1, Processing Unit 2).
    /// Its extension units are not documented, so the app only supports the standard UVC controls.
    public static let v2X = KiyoDevice(
        name: "Kiyo V2 X", vendorID: 0x1532, productID: 0x0E0C, interface: 0,
        processingUnit: 2, razerCommands: false, firmwareUpdater: nil, supports4K: false)

    /// Kiyo Pro (the original 1080p model), USB 1532:0E05. Same unit ids as the Pro Ultra: Camera
    /// Terminal 1, Processing Unit 3, VideoControl interface 0. Its two extension units (GUIDs
    /// 2c49d16a-32b8-4485-3ea8-643a152362f2 and 23e49ed0-1178-4f31-ae52-d2fb8a8d3b48) differ from the
    /// Pro Ultra's and are not documented, so the app only supports the standard UVC controls.
    public static let kiyoPro = KiyoDevice(
        name: "Kiyo Pro", vendorID: 0x1532, productID: 0x0E05, interface: 0,
        processingUnit: 3, razerCommands: false, firmwareUpdater: nil, supports4K: false)

    /// Kiyo (the original 1080p model with a ring light), USB 1532:0E03. Same unit ids and the same two
    /// extension-unit GUIDs as the Kiyo Pro: Camera Terminal 1, Processing Unit 3, VideoControl interface 0.
    /// The extension units are not documented, so the app only supports the standard UVC controls and
    /// cannot control the ring light.
    public static let kiyo = KiyoDevice(
        name: "Kiyo", vendorID: 0x1532, productID: 0x0E03, interface: 0,
        processingUnit: 3, razerCommands: false, firmwareUpdater: nil, supports4K: false)

    /// Kiyo X, USB 1532:0E06. Same unit layout as the V2 Pro and V2 X: Camera Terminal 1, Processing Unit 2,
    /// VideoControl interface 0. Its two extension units (GUIDs 0fb885c3-68c2-4547-90f7-8f47579d95fc and
    /// 63610682-5070-49ab-b8cc-b3855e8d221d) are not documented, so the app only supports the standard UVC controls.
    public static let kiyoX = KiyoDevice(
        name: "Kiyo X", vendorID: 0x1532, productID: 0x0E06, interface: 0,
        processingUnit: 2, razerCommands: false, firmwareUpdater: nil, supports4K: false)

    public static let all: [KiyoDevice] = [proUltra, v2Pro, v2, v2X, kiyoPro, kiyo, kiyoX]

    /// Razer's USB vendor id. A Razer camera that is not in `all` is one the app does not support yet.
    public static let razerVendorID: UInt16 = 0x1532
}
