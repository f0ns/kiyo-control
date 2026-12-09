import Testing
@testable import KiyoKit

@Suite struct USBLinkTests {
    @Test func usb2IsTooSlowFor4K() {
        #expect(USBLink(bitsPerSecond: 480_000_000).limits4K)
        #expect(!USBLink(bitsPerSecond: 5_000_000_000).limits4K)
        #expect(!USBLink(bitsPerSecond: 10_000_000_000).limits4K)
    }

    @Test func namesTheLink() {
        #expect(USBLink(bitsPerSecond: 480_000_000).name == "USB 2")
        #expect(USBLink(bitsPerSecond: 5_000_000_000).name == "USB 3")
    }

    @Test func formatsTheBCDFirmwareVersion() {
        #expect(USBLink.firmwareVersion(bcd: 0x0102) == "1.02")
        #expect(USBLink.firmwareVersion(bcd: 0x1010) == "10.10")
        #expect(USBLink.firmwareVersion(bcd: 0x0009) == "0.09")
    }

    @Test func onlyTheProUltraLinksAFirmwareUpdater() {
        #expect(KiyoDevice.proUltra.firmwareUpdater?.absoluteString == "https://mysupport.razer.com/app/answers/detail/a_id/9777")
        #expect(KiyoDevice.v2Pro.firmwareUpdater == nil)
        #expect(KiyoDevice.v2.firmwareUpdater == nil)
    }

    @Test func noticesWarnWhen4KCameraIsOnUSB2() {
        let usb2 = USBLink(bitsPerSecond: 480_000_000)
        let notices = usb2.notices(supports4K: true)
        #expect(notices.count == 1)
        #expect(notices[0].id == "usb2-4k")
        #expect(notices[0].title.contains("4K"))
        #expect(notices[0].message.contains("USB 3"))

        #expect(USBLink(bitsPerSecond: 5_000_000_000).notices(supports4K: true).isEmpty)
        #expect(usb2.notices(supports4K: false).isEmpty)
    }

}
