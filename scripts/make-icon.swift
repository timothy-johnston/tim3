import AppKit

let size = 1024.0
let outputFolder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func drawIcon(in context: CGContext) {
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
    context.addPath(shape)
    context.setFillColor(color(0x1E2229))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(shape)
    context.clip()
    let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [color(0x2B313C), color(0x1B1F26)] as CFArray,
        locations: [0, 1]
    )!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])

    let sidebar = CGRect(x: tile.minX, y: tile.minY, width: 250, height: tile.height)
    context.setFillColor(color(0x161A20, 0.85))
    context.fill(sidebar)
    context.setFillColor(color(0x2C313A))
    context.fill(CGRect(x: sidebar.maxX, y: tile.minY, width: 4, height: tile.height))

    let rowWidths: [CGFloat] = [150, 118, 136, 96]
    for (index, width) in rowWidths.enumerated() {
        let y = tile.maxY - 170 - CGFloat(index) * 74
        if index == 0 {
            context.setFillColor(color(0x2C3340))
            context.addPath(CGPath(roundedRect: CGRect(x: tile.minX + 22, y: y - 22, width: 206, height: 56), cornerWidth: 14, cornerHeight: 14, transform: nil))
            context.fillPath()
            context.setFillColor(color(0x5CC59A))
            context.fillEllipse(in: CGRect(x: tile.minX + 40, y: y - 1, width: 14, height: 14))
        }
        context.setFillColor(color(index == 0 ? 0xD6DBE2 : 0x8E97A5, index == 0 ? 1 : 0.8))
        context.addPath(CGPath(roundedRect: CGRect(x: tile.minX + 68, y: y, width: width, height: 12), cornerWidth: 6, cornerHeight: 6, transform: nil))
        context.fillPath()
    }

    context.setStrokeColor(color(0xD6DBE2))
    context.setLineWidth(34)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    let promptX = sidebar.maxX + 110
    let promptY = tile.midY + 40
    context.move(to: CGPoint(x: promptX, y: promptY + 95))
    context.addLine(to: CGPoint(x: promptX + 105, y: promptY))
    context.addLine(to: CGPoint(x: promptX, y: promptY - 95))
    context.strokePath()
    context.setFillColor(color(0x5CC59A))
    context.addPath(CGPath(roundedRect: CGRect(x: promptX + 160, y: promptY - 112, width: 170, height: 34), cornerWidth: 17, cornerHeight: 17, transform: nil))
    context.fillPath()
    context.restoreGState()

    context.addPath(shape)
    context.setStrokeColor(color(0xFFFFFF, 0.08))
    context.setLineWidth(3)
    context.strokePath()
}

func png(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    let context = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    context.scaleBy(x: CGFloat(pixels) / size, y: CGFloat(pixels) / size)
    drawIcon(in: context)
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(points: Int, scale: Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
var images: [String] = []
for (points, scale) in sizes {
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try png(pixels: points * scale).write(to: outputFolder.appendingPathComponent(name))
    images.append("""
        { "filename" : "\(name)", "idiom" : "mac", "scale" : "\(scale)x", "size" : "\(points)x\(points)" }
    """)
}
let contents = """
{
  "images" : [
\(images.joined(separator: ",\n"))
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try contents.write(to: outputFolder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
