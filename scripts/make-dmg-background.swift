// Draws the background of the installer window. From the project root:
// swift scripts/make-dmg-background.swift
//
// The icon positions are in packaging/DS_Store: 128 pt icons centred at (170, 215) and (490, 215)
// in a 660 × 420 pt window. The blue is a middle tone, so Finder's labels are readable in both
// black and white.
import AppKit
import SwiftUI

struct Trail: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 258, y: 232))
        p.addCurve(to: CGPoint(x: 398, y: 208), control1: CGPoint(x: 300, y: 262), control2: CGPoint(x: 345, y: 178))
        return p
    }
}

struct ArrowHead: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 383, y: 188))
        p.addLine(to: CGPoint(x: 402, y: 210))
        p.addLine(to: CGPoint(x: 375, y: 220))
        return p
    }
}

struct Sparkle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        p.move(to: CGPoint(x: c.x, y: r.minY))
        for end in [CGPoint(x: r.maxX, y: c.y), CGPoint(x: c.x, y: r.maxY), CGPoint(x: r.minX, y: c.y), CGPoint(x: c.x, y: r.minY)] {
            p.addQuadCurve(to: end, control: c)
        }
        return p
    }
}

struct Background: View {
    let gold = LinearGradient(colors: [Color(red: 1, green: 0.80, blue: 0.20), Color(red: 1, green: 0.95, blue: 0.70)],
                              startPoint: .leading, endPoint: .trailing)

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.42, green: 0.55, blue: 1), Color(red: 0.31, green: 0.43, blue: 0.93)],
                           startPoint: .top, endPoint: .bottom)
            // A soft light behind each icon lifts the blue app icon off the blue background.
            ForEach([170.0, 490.0], id: \.self) { x in
                Circle().fill(RadialGradient(colors: [.white.opacity(0.55), .white.opacity(0)], center: .center, startRadius: 30, endRadius: 112))
                    .frame(width: 224, height: 224).position(x: x, y: 207)
            }
            Group {
                Trail().stroke(gold, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                ArrowHead().stroke(gold, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            }
            .shadow(color: Color(red: 1, green: 0.85, blue: 0.3).opacity(0.7), radius: 7)
            ForEach([(288.0, 200.0, 15.0), (322, 252, 11), (352, 172, 19)], id: \.0) { x, y, size in
                Sparkle().fill(Color(red: 1, green: 0.96, blue: 0.78)).frame(width: size, height: size).position(x: x, y: y)
            }
            VStack(spacing: 5) {
                Text("Drag Buff to Applications").font(.system(size: 25, weight: .heavy, design: .rounded))
                Text("Then open it and get your words in shape.").font(.system(size: 14, weight: .medium, design: .rounded)).opacity(0.95)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            .frame(width: 660)
            .offset(y: 42)
        }
        .frame(width: 660, height: 420)
    }
}

MainActor.assumeIsolated {
    // One TIFF with both resolutions, which is what Finder needs to be sharp on every display.
    let image = NSMutableData()
    let destination = CGImageDestinationCreateWithData(image, "public.tiff" as CFString, 2, nil)!
    for scale in [1.0, 2.0] {
        let renderer = ImageRenderer(content: Background())
        renderer.scale = scale
        CGImageDestinationAddImage(destination, renderer.cgImage!, [
            kCGImagePropertyDPIWidth: 72 * scale, kCGImagePropertyDPIHeight: 72 * scale,
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFCompression: 5],
        ] as CFDictionary)
    }
    precondition(CGImageDestinationFinalize(destination))
    image.write(toFile: "packaging/background.tiff", atomically: true)
}
