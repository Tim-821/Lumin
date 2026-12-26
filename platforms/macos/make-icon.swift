import AppKit
import CoreGraphics
import Foundation

// Renders the LUMIN (流明) Tyndall-effect (丁达尔效应) icon.
// Usage:
//   swift make-icon.swift <out.iconset>
//   swift make-icon.swift --png <out.png> [size]

func drawTyndallIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let corner = s * 0.2237
    let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // 1. Deep obsidian background gradient (top-left -> bottom-right in CG bottom-left coords)
    let bgColors = [
        CGColor(red: 0.043, green: 0.047, blue: 0.063, alpha: 1.0),
        CGColor(red: 0.090, green: 0.098, blue: 0.137, alpha: 1.0),
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: 0, y: s),
            end: CGPoint(x: s, y: 0),
            options: []
        )
    }

    // Light source aperture in top-left (CG origin is bottom-left)
    let src = CGPoint(x: s * 0.25, y: s * 0.78)

    // 2. Soft ambient radial halo
    let haloColors = [
        CGColor(red: 1.0, green: 0.992, blue: 0.969, alpha: 0.92),
        CGColor(red: 0.965, green: 0.953, blue: 0.918, alpha: 0.44),
        CGColor(red: 0.722, green: 0.769, blue: 0.847, alpha: 0.12),
        CGColor(red: 0.043, green: 0.047, blue: 0.063, alpha: 0.0),
    ] as CFArray
    if let haloGrad = CGGradient(colorsSpace: colorSpace, colors: haloColors, locations: [0.0, 0.22, 0.56, 1.0]) {
        ctx.drawRadialGradient(
            haloGrad,
            startCenter: src,
            startRadius: 0,
            endCenter: src,
            endRadius: s * 0.56,
            options: []
        )
    }

    // Helper for volumetric volumetric wedge beam
    func drawBeam(points: [CGPoint], endPt: CGPoint, colors: [CGColor], locs: [CGFloat]) {
        ctx.saveGState()
        let path = CGMutablePath()
        path.move(to: points[0])
        for p in points.dropFirst() { path.addLine(to: p) }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.clip()
        if let g = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: locs) {
            ctx.drawLinearGradient(g, start: src, end: endPt, options: [.drawsAfterEndLocation])
        }
        ctx.restoreGState()
    }

    // 3. Four layered volumetric Tyndall god-rays fanning down-right
    drawBeam(
        points: [
            CGPoint(x: s * 0.24, y: s * 0.80),
            CGPoint(x: s * 1.04, y: s * 0.56),
            CGPoint(x: s * 1.04, y: s * 0.24),
            CGPoint(x: s * 0.25, y: s * 0.77),
        ],
        endPt: CGPoint(x: s * 0.96, y: s * 0.20),
        colors: [
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.42),
            CGColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 0.14),
            CGColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 0.0),
        ],
        locs: [0.0, 0.50, 1.0]
    )

    drawBeam(
        points: [
            CGPoint(x: s * 0.245, y: s * 0.795),
            CGPoint(x: s * 1.02, y: s * 0.34),
            CGPoint(x: s * 0.68, y: -s * 0.04),
            CGPoint(x: s * 0.235, y: s * 0.77),
        ],
        endPt: CGPoint(x: s * 0.86, y: s * 0.12),
        colors: [
            CGColor(red: 1.0, green: 0.992, blue: 0.969, alpha: 0.92),
            CGColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 0.46),
            CGColor(red: 0.78, green: 0.83, blue: 0.89, alpha: 0.12),
            CGColor(red: 0.78, green: 0.83, blue: 0.89, alpha: 0.0),
        ],
        locs: [0.0, 0.30, 0.74, 1.0]
    )

    drawBeam(
        points: [
            CGPoint(x: s * 0.24, y: s * 0.785),
            CGPoint(x: s * 0.64, y: -s * 0.04),
            CGPoint(x: s * 0.36, y: -s * 0.04),
            CGPoint(x: s * 0.23, y: s * 0.765),
        ],
        endPt: CGPoint(x: s * 0.54, y: s * 0.02),
        colors: [
            CGColor(red: 1.0, green: 0.992, blue: 0.96, alpha: 0.34),
            CGColor(red: 0.74, green: 0.78, blue: 0.85, alpha: 0.10),
            CGColor(red: 0.74, green: 0.78, blue: 0.85, alpha: 0.0),
        ],
        locs: [0.0, 0.52, 1.0]
    )

    // Thin razor-sharp warm core shaft
    drawBeam(
        points: [
            CGPoint(x: s * 0.25, y: s * 0.788),
            CGPoint(x: s * 0.90, y: s * 0.12),
            CGPoint(x: s * 0.76, y: s * 0.02),
            CGPoint(x: s * 0.242, y: s * 0.774),
        ],
        endPt: CGPoint(x: s * 0.82, y: s * 0.08),
        colors: [
            CGColor(red: 1.0, green: 0.995, blue: 0.975, alpha: 0.55),
            CGColor(red: 1.0, green: 0.985, blue: 0.955, alpha: 0.16),
            CGColor(red: 1.0, green: 0.985, blue: 0.955, alpha: 0.0),
        ],
        locs: [0.0, 0.55, 1.0]
    )

    // 4. Floating illuminated dust motes inside the cone
    let motes: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (0.46, 0.56, 0.011, 0.84),
        (0.56, 0.46, 0.008, 0.70),
        (0.67, 0.40, 0.013, 0.54),
        (0.59, 0.30, 0.007, 0.46),
        (0.76, 0.27, 0.009, 0.38),
        (0.41, 0.48, 0.006, 0.58),
    ]
    for (mx, my, mr, ma) in motes {
        let r = s * mr
        ctx.setFillColor(CGColor(red: 1.0, green: 0.992, blue: 0.965, alpha: ma))
        ctx.fillEllipse(in: CGRect(x: s * mx - r, y: s * my - r, width: r * 2, height: r * 2))
    }

    // 5. Pinhole light core
    let glowR = s * 0.062
    ctx.setFillColor(CGColor(red: 1.0, green: 0.992, blue: 0.969, alpha: 0.28))
    ctx.fillEllipse(in: CGRect(x: src.x - glowR, y: src.y - glowR, width: glowR * 2, height: glowR * 2))
    let coreR = s * 0.026
    ctx.setFillColor(CGColor(red: 1.0, green: 0.995, blue: 0.975, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: src.x - coreR, y: src.y - coreR, width: coreR * 2, height: coreR * 2))

    ctx.restoreGState()

    // 6. Subtle specular inner border
    ctx.saveGState()
    let borderInset = max(1.0, s * 0.006)
    let borderRect = rect.insetBy(dx: borderInset, dy: borderInset)
    let borderPath = CGPath(roundedRect: borderRect, cornerWidth: corner - borderInset, cornerHeight: corner - borderInset, transform: nil)
    ctx.addPath(borderPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.14))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "LuminIcon", code: 1)
    }
    try data.write(to: url)
}

let args = CommandLine.arguments
if args.count >= 3 && args[1] == "--png" {
    let outPath = args[2]
    let size = args.count >= 4 ? (Int(args[3]) ?? 192) : 192
    guard let img = drawTyndallIcon(size: size) else { exit(1) }
    try writePNG(img, to: URL(fileURLWithPath: outPath))
    exit(0)
}

guard args.count >= 2 else {
    fputs("Usage: make-icon.swift <out.iconset> | --png <out.png> [size]\n", stderr)
    exit(1)
}

let iconsetDir = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, sz) in specs {
    guard let img = drawTyndallIcon(size: sz) else { exit(1) }
    try writePNG(img, to: iconsetDir.appendingPathComponent(name))
}
print("Generated Tyndall AppIcon.iconset at \(iconsetDir.path)")
