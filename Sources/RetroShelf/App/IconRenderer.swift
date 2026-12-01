import SwiftUI

/// Renders the app icon (`RetroShelf --make-icon out.png`) and UI snapshots for checks.
enum IconRenderer {
    @MainActor
    static func run(args: [String]) -> Never {
        let out = URL(fileURLWithPath: args.count > 2 ? args[2] : "icon.png")
        let renderer = ImageRenderer(content: AppIconView().frame(width: 1024, height: 1024))
        renderer.scale = 1
        if let cg = renderer.cgImage, let png = cg.pngData() {
            try? png.write(to: out)
            print("wrote \(out.path)")
            exit(0)
        }
        print("icon render failed")
        exit(1)
    }
}

struct AppIconView: View {
    var body: some View {
        ZStack {
            // macOS icon grid: 824pt body inside a 1024 canvas.
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x3A2346), Color(hex: 0x160E1C)], startPoint: .top, endPoint: .bottom))
                .frame(width: 824, height: 824)
                .overlay(
                    RoundedRectangle(cornerRadius: 185, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 6)
                )
                .shadow(color: .black.opacity(0.45), radius: 24, y: 14)

            // Shelf plank
            VStack(spacing: 0) {
                Rectangle().fill(ShelfColors.woodLight).frame(height: 26)
                Rectangle().fill(LinearGradient(colors: [ShelfColors.wood, ShelfColors.woodDark], startPoint: .top, endPoint: .bottom)).frame(height: 70)
            }
            .frame(width: 824)
            .offset(y: 250)
            .mask(RoundedRectangle(cornerRadius: 185, style: .continuous).frame(width: 824, height: 824))

            // Cartridge
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 34)
                    .fill(LinearGradient(colors: [Color(hex: 0xE8545A), Color(hex: 0xB0302F)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 34).stroke(Color(hex: 0xFF8A80), lineWidth: 8)
                VStack(spacing: 22) {
                    HStack(spacing: 16) {
                        ForEach(0..<6, id: \.self) { _ in Capsule().fill(Color(hex: 0x8E2620)).frame(width: 40, height: 14) }
                    }
                    .padding(.top, 34)
                    ZStack {
                        LinearGradient(colors: [Color(hex: 0x5FCDE4), Color(hex: 0x2A3F8F)], startPoint: .top, endPoint: .bottom)
                        Canvas { ctx, size in
                            var rng = SeededRNG(11)
                            let cell: CGFloat = 20
                            for x in stride(from: 0.0, to: size.width, by: cell) {
                                let h = Double(Int.random(in: 2...5, using: &rng)) * cell
                                ctx.fill(Path(CGRect(x: x, y: size.height - h, width: cell, height: h)), with: .color(Color(hex: 0x3E8948)))
                                ctx.fill(Path(CGRect(x: x, y: size.height - h, width: cell, height: 6)), with: .color(Color(hex: 0x63C74D)))
                            }
                        }
                        VStack(spacing: 14) {
                            PixelText("RETRO", size: 11, color: .white, shadow: Color(hex: 0x1B1F3B))
                            PixelText("SHELF", size: 11, color: Color(hex: 0xFEE761), shadow: Color(hex: 0x743F39))
                        }
                        .offset(y: -30)
                    }
                    .frame(width: 400, height: 330)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.4), lineWidth: 6))
                }
            }
            .frame(width: 470, height: 560)
            .shadow(color: .black.opacity(0.5), radius: 20, y: 16)
            .offset(y: -76)
        }
        .frame(width: 1024, height: 1024)
    }
}
