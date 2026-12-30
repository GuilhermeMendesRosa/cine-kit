import CoreGraphics

// Picks the largest mode up to 1920 wide, the size the screens were drawn for.
let display = CGMainDisplayID()
let modes = (CGDisplayCopyAllDisplayModes(display, nil) as? [CGDisplayMode] ?? []).filter { $0.isUsableForDesktopGUI() }
print("modes:", Set(modes.map { "\($0.width)x\($0.height)" }).sorted().joined(separator: " "))
if let best = modes.filter({ $0.width <= 1920 && $0.height <= 1200 }).max(by: { $0.width * $0.height < $1.width * $1.height }) {
    print("set \(best.width)x\(best.height):", CGDisplaySetDisplayMode(display, best, nil).rawValue)
}
