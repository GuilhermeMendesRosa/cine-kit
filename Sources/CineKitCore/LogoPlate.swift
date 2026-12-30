/// Picks the plate behind a channel logo: white, or dark when the logo is made for dark backgrounds (ADR 0026).
public enum LogoPlate {
    // Set from the logos of a real playlist: white details, or a white background of its own, do not make a logo need the dark plate.
    private static let minTransparent = 0.4
    private static let minWhiteInk = 0.15
    private static let whiteLevel: UInt8 = 200
    private static let minInkAlpha: UInt8 = 26

    /// `rgba` has 8 bits per channel, premultiplied.
    public static func needsDark(rgba: some Collection<UInt8>) -> Bool {
        var transparent = 0.0
        var ink = 0.0
        var whiteInk = 0.0
        var bytes = rgba.makeIterator()
        while let red = bytes.next(), let green = bytes.next(), let blue = bytes.next(), let alpha = bytes.next() {
            if alpha < minInkAlpha {
                transparent += 1
            } else {
                ink += 1
                if min(red, green, blue) > whiteLevel { whiteInk += 1 }
            }
        }
        return transparent > minTransparent * (transparent + ink) && whiteInk > minWhiteInk * ink
    }
}
