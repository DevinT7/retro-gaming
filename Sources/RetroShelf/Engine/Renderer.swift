import MetalKit
import SwiftUI

/// Display settings shared by the renderer.
struct DisplayOptions: Equatable {
    var crt: Bool = false
    var scanlines: Float = 0.45
    var curvature: Float = 0.06
    var integerScale: Bool = false
    var rotation: Int = 0          // quarter turns counter-clockwise (libretro convention)
    var aspect: Double = 4.0 / 3.0 // display aspect of the (unrotated) image
    var exactScale = 0             // >0: draw at exactly this many device pixels per source pixel
}

/// Draws the latest emulator frame with sharp-bilinear scaling and an optional CRT effect.
final class ScreenRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let sampler: MTLSamplerState
    private var texture: MTLTexture?
    private var lastSerial: UInt64 = .max
    private weak var lastExchange: FrameExchange?
    private var overlayTexture: MTLTexture?
    private var overlaySerial: UInt64 = .max
    private weak var lastOverlayExchange: FrameExchange?
    private var start = CACurrentMediaTime()

    /// A second picture drawn on top, positioned in source-pixel coordinates (TV previews, toasts).
    struct Overlay {
        let exchange: FrameExchange
        let x, y, w, h: Double
        var crt: Bool
        var rotation = 0
    }

    var exchange: FrameExchange?
    var options = DisplayOptions()
    /// Where the main picture was last drawn (drawable pixels) and its source size, for mouse mapping.
    private(set) var lastViewport = CGRect.zero
    private(set) var lastSourceSize = CGSize.zero
    var overlay: Overlay?
    /// Called at the start of every frame with the drawable size, to set exchange/options/overlay.
    var onFrame: ((CGSize, ScreenRenderer) -> Void)?

    init?(device: MTLDevice) {
        self.device = device
        guard let q = device.makeCommandQueue() else { return nil }
        queue = q
        do {
            let lib = try device.makeLibrary(source: ScreenRenderer.shader, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = lib.makeFunction(name: "screen_vertex")
            desc.fragmentFunction = lib.makeFunction(name: "screen_fragment")
            desc.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            NSLog("RetroShelf shader error: \(error)")
            return nil
        }
        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear
        sd.magFilter = .linear
        sd.sAddressMode = .clampToEdge
        sd.tAddressMode = .clampToEdge
        sampler = device.makeSamplerState(descriptor: sd)!
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    private func upload(_ ex: FrameExchange, into tex: inout MTLTexture?, serial: inout UInt64, last: inout FrameExchange?) -> (Int, Int) {
        var size = (0, 0)
        if last !== ex { serial = .max; last = ex }
        ex.read { px, w, h, s in
            size = (w, h)
            if tex == nil || tex!.width != w || tex!.height != h {
                let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
                td.usage = .shaderRead
                td.storageMode = .shared
                tex = device.makeTexture(descriptor: td)
                serial = .max
            }
            if s != serial {
                tex?.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: px, bytesPerRow: w * 4)
                serial = s
            }
        }
        return size
    }

    func draw(in view: MTKView) {
        onFrame?(view.drawableSize, self)
        guard let exchange else { return }
        var last = lastExchange
        let (srcW, srcH) = upload(exchange, into: &texture, serial: &lastSerial, last: &last)
        lastExchange = last
        guard let texture, srcW > 0,
              let rpd = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cb = queue.makeCommandBuffer() else { return }
        rpd.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        rpd.colorAttachments[0].loadAction = .clear
        guard let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else { return }

        // Fit the (possibly rotated) image into the drawable.
        let dw = Double(view.drawableSize.width), dh = Double(view.drawableSize.height)
        let rotated = options.rotation % 2 == 1
        let aspect = rotated ? 1 / options.aspect : options.aspect
        var vw = dw, vh = dw / aspect
        if vh > dh { vh = dh; vw = dh * aspect }
        if options.exactScale > 0 {
            vw = Double(srcW * options.exactScale); vh = Double(srcH * options.exactScale)
        } else if options.integerScale {
            let baseH = Double(rotated ? srcW : srcH)
            let scale = floor(vh / baseH)
            if scale >= 1 { vh = baseH * scale; vw = vh * aspect }
        }
        let vx = ((dw - vw) / 2).rounded(), vy = ((dh - vh) / 2).rounded()
        lastViewport = CGRect(x: vx, y: vy, width: vw.rounded(), height: vh.rounded())
        lastSourceSize = CGSize(width: srcW, height: srcH)
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentSamplerState(sampler, index: 0)
        drawQuad(enc, texture: texture, srcW: srcW, srcH: srcH, x: vx, y: vy, w: vw.rounded(), h: vh.rounded(),
                 crt: options.crt, rotation: options.rotation)

        if let ov = overlay {
            var lastO = lastOverlayExchange
            let (ow, oh) = upload(ov.exchange, into: &overlayTexture, serial: &overlaySerial, last: &lastO)
            lastOverlayExchange = lastO
            if let ot = overlayTexture, ow > 0 {
                let sx = vw / Double(rotated ? srcH : srcW), sy = vh / Double(rotated ? srcW : srcH)
                drawQuad(enc, texture: ot, srcW: ow, srcH: oh, x: (vx + ov.x * sx).rounded(), y: (vy + ov.y * sy).rounded(),
                         w: (ov.w * sx).rounded(), h: (ov.h * sy).rounded(), crt: ov.crt, rotation: ov.rotation)
            }
        }
        enc.endEncoding()
        cb.present(drawable)
        cb.commit()
    }

    private func drawQuad(_ enc: MTLRenderCommandEncoder, texture: MTLTexture, srcW: Int, srcH: Int, x: Double, y: Double, w: Double, h: Double,
                          crt: Bool, rotation: Int) {
        guard w > 0, h > 0 else { return }
        let rotated = rotation % 2 == 1
        enc.setViewport(MTLViewport(originX: x, originY: y, width: w, height: h, znear: 0, zfar: 1))
        var u = Uniforms(srcSize: SIMD2(Float(srcW), Float(srcH)),
                         outSize: SIMD2(Float(rotated ? h : w), Float(rotated ? w : h)),
                         crt: crt ? 1 : 0, scan: options.scanlines, curve: options.curvature,
                         time: Float(CACurrentMediaTime() - start), rotation: Int32(rotation))
        enc.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.setFragmentTexture(texture, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    struct Uniforms {
        var srcSize: SIMD2<Float>
        var outSize: SIMD2<Float>
        var crt: Float
        var scan: Float
        var curve: Float
        var time: Float
        var rotation: Int32
    }

    static let shader = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms { float2 srcSize; float2 outSize; float crt; float scan; float curve; float time; int rotation; };
    struct VOut { float4 pos [[position]]; float2 uv; };

    vertex VOut screen_vertex(uint vid [[vertex_id]], constant Uniforms &u [[buffer(0)]]) {
        float2 p = float2((vid << 1) & 2, vid & 2);
        VOut o;
        o.pos = float4(p * float2(2, -2) + float2(-1, 1), 0, 1);
        float2 uv = p;
        // Rotate texture coordinates for vertical arcade games (CCW quarter turns).
        for (int i = 0; i < u.rotation; i++) { uv = float2(1.0 - uv.y, uv.x); }
        o.uv = uv;
        return o;
    }

    static float3 sharpSample(texture2d<float> t, sampler s, float2 uv, float2 src, float2 outSize) {
        float2 texel = uv * src;
        float2 scale = max(outSize / src, float2(1.0));
        float2 tf = floor(texel);
        float2 center = fract(texel) - 0.5;
        float2 range = 0.5 - 0.5 / scale;
        float2 f = (center - clamp(center, -range, range)) * scale + 0.5;
        return t.sample(s, (tf + f) / src).rgb;
    }

    fragment float4 screen_fragment(VOut in [[stage_in]], constant Uniforms &u [[buffer(0)]],
                                    texture2d<float> tex [[texture(0)]], sampler smp [[sampler(0)]]) {
        float2 uv = in.uv;
        if (u.crt < 0.5) {
            return float4(sharpSample(tex, smp, uv, u.srcSize, u.outSize), 1);
        }
        // Barrel distortion.
        float2 cc = uv * 2.0 - 1.0;
        cc *= 1.0 + u.curve * (cc.yx * cc.yx);
        float2 cuv = cc * 0.5 + 0.5;
        if (any(cuv < 0.0) || any(cuv > 1.0)) return float4(0, 0, 0, 1);

        // Soft horizontal blur + sharp vertical for a beam-like look.
        float2 px = 1.0 / u.srcSize;
        float3 col = sharpSample(tex, smp, cuv, u.srcSize, u.outSize) * 0.7;
        col += tex.sample(smp, cuv + float2(px.x * 0.6, 0)).rgb * 0.15;
        col += tex.sample(smp, cuv - float2(px.x * 0.6, 0)).rgb * 0.15;

        // Scanlines: darken between source rows, brighter pixels bloom through.
        float lum = dot(col, float3(0.299, 0.587, 0.114));
        float row = fract(cuv.y * u.srcSize.y);
        float beam = mix(1.0 - u.scan, 1.0, smoothstep(0.0, 0.5, 1.0 - abs(row - 0.5) * 2.0 + lum * 0.35));
        col *= beam;

        // Aperture-grille mask on output pixels.
        float m = fmod(in.pos.x, 3.0);
        float3 mask = m < 1.0 ? float3(1.0, 0.82, 0.82) : (m < 2.0 ? float3(0.82, 1.0, 0.82) : float3(0.82, 0.82, 1.0));
        col *= mix(float3(1.0), mask, 0.55);

        // Vignette + brightness compensation + tiny flicker.
        float2 v = cuv * (1.0 - cuv);
        float vig = pow(clamp(v.x * v.y * 18.0, 0.0, 1.0), 0.25);
        col *= vig * 1.32 * (1.0 + 0.008 * sin(u.time * 120.0));
        return float4(col, 1);
    }
    """
}

/// SwiftUI wrapper around the Metal game screen.
struct GameScreenView: NSViewRepresentable {
    let exchange: FrameExchange
    var options: DisplayOptions

    func makeCoordinator() -> ScreenRenderer? {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        return ScreenRenderer(device: device)
    }

    func makeNSView(context: Context) -> MTKView {
        let v = MTKView()
        v.device = context.coordinator?.device
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 120
        v.framebufferOnly = true
        v.delegate = context.coordinator
        v.layer?.isOpaque = true
        context.coordinator?.exchange = exchange
        context.coordinator?.options = options
        return v
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        context.coordinator?.exchange = exchange
        context.coordinator?.options = options
    }
}
