import Testing
@testable import CineKitCore

struct LogoPlateTests {
    /// RGBA pixels, premultiplied like the bitmaps of Core Graphics.
    private func image(_ pixels: (count: Int, rgba: [UInt8])...) -> [UInt8] {
        pixels.flatMap { Array(repeating: $0.rgba, count: $0.count).joined() }
    }

    private let clear: [UInt8] = [0, 0, 0, 0]
    private let white: [UInt8] = [255, 255, 255, 255]
    private let red: [UInt8] = [220, 20, 30, 255]

    @Test func whiteInkOnTransparentNeedsDark() {
        #expect(LogoPlate.needsDark(rgba: image((60, clear), (40, white))))
        // Alpha below 26 is transparent.
        #expect(LogoPlate.needsDark(rgba: image((60, [25, 25, 25, 25]), (40, white))))
        // A white name next to a colored symbol disappears on white too.
        #expect(LogoPlate.needsDark(rgba: image((60, clear), (10, white), (30, red))))
    }

    @Test func coloredInkStaysLight() {
        #expect(!LogoPlate.needsDark(rgba: image((60, clear), (40, red))))
        // A few white details inside the logo are not enough.
        #expect(!LogoPlate.needsDark(rgba: image((60, clear), (5, white), (35, red))))
        // White starts above 200.
        #expect(!LogoPlate.needsDark(rgba: image((60, clear), (40, [200, 200, 200, 255]))))
    }

    @Test func opaqueWhiteBackgroundStaysLight() {
        #expect(!LogoPlate.needsDark(rgba: image((60, white), (40, red))))
        // A white logo that brings its own background: only the corners are transparent.
        #expect(!LogoPlate.needsDark(rgba: image((40, clear), (30, white), (30, red))))
        // Alpha 26 is already ink.
        #expect(!LogoPlate.needsDark(rgba: image((40, clear), (20, [26, 26, 26, 26]), (40, white))))
    }

    @Test func emptyImageStaysLight() {
        #expect(!LogoPlate.needsDark(rgba: []))
        #expect(!LogoPlate.needsDark(rgba: image((100, clear))))
    }
}
