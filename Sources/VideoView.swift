import CoreVideo
import MetalKit
import UIKit

/// Draws the newest received frame, letterboxed to keep the aspect ratio, and the PC's mouse pointer on top
/// of it. The pointer is a separate layer, so it moves without waiting for the next frame. Frames can be submitted from
/// any thread; if frames arrive faster than the screen can draw them, older ones are dropped.
final class VideoView: MTKView {
    /// Called on the main thread each time a frame has been drawn (used for the FPS counter).
    var onFrameDrawn: (() -> Void)?

    private let commandQueue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let textureCache: CVMetalTextureCache
    private var texture: MTLTexture?
    private var decodedTexture: CVMetalTexture?   // owns `texture` when it is a decoded picture, else nil
    private let lock = NSLock()
    private var pending: Frame?
    private var drawScheduled = false

    // The pointer. Main thread only.
    private let pointerArea = UIView()   // covers the picture, so the pointer is cut off at its edges
    private let pointerView = UIImageView()
    private var pointerShape: (id: UInt32, size: CGSize)?
    private var pointerPosition: CursorPosition?
    private var pictureSize = CGSize.zero

    /// Main thread. Hides the pointer while the video is paused.
    var hidesPointer = false {
        didSet { if hidesPointer != oldValue { layoutPointer() } }
    }

    private enum Frame {
        case raw(width: Int, height: Int, bgra: Data)
        case decoded(CVPixelBuffer)
    }

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;
    struct VOut { float4 position [[position]]; float2 uv; };
    vertex VOut vs(uint vid [[vertex_id]]) {
        const float2 p[4] = { float2(-1, -1), float2(1, -1), float2(-1, 1), float2(1, 1) };
        const float2 t[4] = { float2(0, 1), float2(1, 1), float2(0, 0), float2(1, 0) };
        VOut o;
        o.position = float4(p[vid], 0, 1);
        o.uv = t[vid];
        return o;
    }
    fragment float4 fs(VOut in [[stage_in]], texture2d<float> tex [[texture(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        return tex.sample(s, in.uv);
    }
    """

    init() {
        guard let dev = MTLCreateSystemDefaultDevice(), let queue = dev.makeCommandQueue() else {
            fatalError("Metal is not available on this device")
        }
        do {
            let library = try dev.makeLibrary(source: VideoView.shaderSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: "vs")
            desc.fragmentFunction = library.makeFunction(name: "fs")
            desc.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try dev.makeRenderPipelineState(descriptor: desc)
        } catch {
            fatalError("Metal pipeline setup failed: \(error)")
        }
        var newCache: CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, dev, nil, &newCache) == kCVReturnSuccess, let cache = newCache else {
            fatalError("Metal texture cache setup failed")
        }
        textureCache = cache
        commandQueue = queue
        super.init(frame: .zero, device: dev)
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        isPaused = true                  // we draw only when a new frame arrives
        enableSetNeedsDisplay = false
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        isOpaque = true

        pointerArea.isUserInteractionEnabled = false
        pointerArea.clipsToBounds = true
        pointerView.isHidden = true
        pointerArea.addSubview(pointerView)
        addSubview(pointerArea)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Thread-safe. `data` must hold width * height * 4 bytes of BGRA pixels.
    func submit(width: Int, height: Int, bgra: Data) {
        submit(.raw(width: width, height: height, bgra: bgra))
    }

    /// Thread-safe. `picture` must be a Metal-compatible 32BGRA buffer.
    func submit(_ picture: CVPixelBuffer) {
        submit(.decoded(picture))
    }

    private func submit(_ frame: Frame) {
        lock.lock()
        pending = frame
        let needsDraw = !drawScheduled
        drawScheduled = true
        lock.unlock()
        if needsDraw {
            DispatchQueue.main.async { [weak self] in self?.draw() }
        }
    }

    /// Main thread. Forgets the last picture so the next connection starts from black.
    func reset() {
        lock.lock()
        pending = nil
        lock.unlock()
        texture = nil
        decodedTexture = nil
        pictureSize = .zero
        pointerShape = nil
        pointerPosition = nil
        hidesPointer = false
        pointerView.image = nil
        layoutPointer()
    }

    /// Main thread. The new look shows from the next position that refers to it.
    func setPointer(shape: CursorShape) {
        let alphaFirst = CGBitmapInfo(rawValue: CGImageAlphaInfo.first.rawValue).union(.byteOrder32Little)
        guard let provider = CGDataProvider(data: shape.bgra as CFData),
              let image = CGImage(
                width: shape.width, height: shape.height, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: shape.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: alphaFirst,
                provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        pointerView.image = UIImage(cgImage: image)
        pointerShape = (shape.id, CGSize(width: shape.width, height: shape.height))
    }

    /// Main thread.
    func setPointer(position: CursorPosition) {
        pointerPosition = position
        layoutPointer()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutPointer()
    }

    private func layoutPointer() {
        guard !hidesPointer, pictureSize.width > 0, pictureSize.height > 0,
              let position = pointerPosition, position.visible,
              let shape = pointerShape, shape.id == position.shapeId else {
            pointerView.isHidden = true
            return
        }
        let fit = min(bounds.width / pictureSize.width, bounds.height / pictureSize.height)
        let size = CGSize(width: pictureSize.width * fit, height: pictureSize.height * fit)
        pointerArea.frame = CGRect(
            x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
        let scale = size.width / CGFloat(position.desktopWidth)
        pointerView.frame = CGRect(
            x: CGFloat(position.x) * scale, y: CGFloat(position.y) * scale,
            width: shape.size.width * scale, height: shape.size.height * scale)
        pointerView.isHidden = false
    }

    override func draw(_ rect: CGRect) {
        lock.lock()
        let frame = pending
        pending = nil
        drawScheduled = false
        lock.unlock()
        switch frame {
        case .raw(let width, let height, let bgra)?: upload(width, height, bgra)
        case .decoded(let picture)?: use(picture)
        case nil: break
        }

        if let tex = texture, pictureSize != CGSize(width: tex.width, height: tex.height) {
            pictureSize = CGSize(width: tex.width, height: tex.height)
            layoutPointer()
        }

        guard let tex = texture,
              let drawable = currentDrawable,
              let pass = currentRenderPassDescriptor,
              let cmd = commandQueue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

        let dw = Double(drawableSize.width), dh = Double(drawableSize.height)
        let scale = min(dw / Double(tex.width), dh / Double(tex.height))
        let w = Double(tex.width) * scale, h = Double(tex.height) * scale
        enc.setViewport(MTLViewport(originX: (dw - w) / 2, originY: (dh - h) / 2, width: w, height: h, znear: 0, zfar: 1))
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentTexture(tex, index: 0)
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        enc.endEncoding()
        if let decoded = decodedTexture {
            // Keeps the decoder from reusing the picture while the GPU is still reading it.
            cmd.addCompletedHandler { _ in withExtendedLifetime(decoded) {} }
        }
        cmd.present(drawable)
        cmd.commit()
        onFrameDrawn?()
    }

    /// Shows a decoded picture without copying it.
    private func use(_ picture: CVPixelBuffer) {
        var created: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, textureCache, picture, nil, .bgra8Unorm,
            CVPixelBufferGetWidth(picture), CVPixelBufferGetHeight(picture), 0, &created)
        guard status == kCVReturnSuccess, let wrapped = created, let newTexture = CVMetalTextureGetTexture(wrapped) else { return }
        decodedTexture = wrapped
        texture = newTexture
    }

    private func upload(_ width: Int, _ height: Int, _ data: Data) {
        if decodedTexture != nil {   // that texture is the decoder's memory, so don't write into it
            decodedTexture = nil
            texture = nil
        }
        if texture == nil || texture!.width != width || texture!.height != height {
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            desc.usage = .shaderRead
            texture = device?.makeTexture(descriptor: desc)
        }
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            texture?.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                             withBytes: base, bytesPerRow: width * 4)
        }
    }
}
