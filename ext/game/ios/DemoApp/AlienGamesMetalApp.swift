// ext/game/ios/DemoApp/AlienGamesMetalApp.swift -- Native UIKit + Apple Metal iOS .app
// linking pure-Alien arm64 Hyperion 3D v2 directly via CAlienGameABI (zero WebView).

import UIKit
import Metal
import MetalKit
import AVFoundation
import Darwin

// The synth voice of ag_apple_host_s.als, shared by the main thread and the CoreAudio real-time thread without a lock
// and without capturing the UIViewController inside the audio render callback.
final class NativeSynthState {
  private let voice = UnsafeMutablePointer<UInt32>.allocate(capacity: 4)

  init() { voice.initialize(repeating: 0, count: 4) }
  deinit { voice.deallocate() }

  func trigger(sfx: UInt32) { _ = ag_apple_voice_trigger(voice, 16, Int64(sfx)) }

  // The leaf writes nothing to a buffer list that it refuses. Such a block is silent and CoreAudio gets the error.
  func render(frameCount: Int, sampleRate: Float, abl: UnsafeMutableAudioBufferListPointer, isSilence: UnsafeMutablePointer<ObjCBool>) -> OSStatus {
    if ag_apple_voice_render(voice, 16, abl.unsafePointer, Int64(8 + 16 * abl.count), Int64(frameCount), sampleRate) < 0 {
      for buf in abl { if let data = buf.mData { memset(data, 0, Int(buf.mDataByteSize)) } }
      isSilence.pointee = true
      return kAudioUnitErr_FormatNotSupported
    }
    return noErr
  }
}

// The native Alien game object owns the queue and worker until ag_bridge_close.
@_silgen_name("ag_bridge_open") func ag_bridge_open(_ mutexSize: Int32, _ conditionSize: Int32) -> UnsafeMutableRawPointer?
@_silgen_name("ag_bridge_close") func ag_bridge_close(_ ctx: UnsafeMutableRawPointer?) -> Int32
@_silgen_name("ag_bridge_init") func ag_bridge_init(_ ctx: UnsafeMutableRawPointer?, _ seed: Int32, _ vw: Int32, _ vh: Int32) -> Int32
@_silgen_name("ag_bridge_step") func ag_bridge_step(_ ctx: UnsafeMutableRawPointer?, _ inPtr: UnsafePointer<UInt8>, _ inLen: Int32, _ dtUs: Int32) -> Int32
@_silgen_name("ag_bridge_step_ovr") func ag_bridge_step_ovr(_ ctx: UnsafeMutableRawPointer?, _ inPtr: UnsafePointer<UInt8>, _ inLen: Int32, _ ovrPtr: UnsafePointer<UInt8>, _ ovrLen: Int32, _ dtUs: Int32) -> Int32
@_silgen_name("ag_bridge_render") func ag_bridge_render(_ ctx: UnsafeMutableRawPointer?, _ outPtr: UnsafeMutablePointer<UInt8>, _ outCap: Int32) -> Int32

private let nativeGameLock = NSLock()
private var nativeGameQueue: UnsafeMutableRawPointer?

// Every bridge call runs under the lock, so no call can use a queue that is being closed.
private func withNativeGame(_ call: (UnsafeMutableRawPointer?) -> Int32) -> Int32 {
  nativeGameLock.lock()
  defer { nativeGameLock.unlock() }
  return call(nativeGameQueue)
}

// Start a game, opening the queue on first use. -3 means that the worker trapped and exited,
// so close that queue and try once more on a new one.
private func startNativeGame(seed: Int32, vw: Int32, vh: Int32) -> Int32 {
  nativeGameLock.lock()
  defer { nativeGameLock.unlock() }
  for _ in 0..<2 {
    if nativeGameQueue == nil {
      nativeGameQueue = ag_bridge_open(
        Int32(MemoryLayout<pthread_mutex_t>.stride), Int32(MemoryLayout<pthread_cond_t>.stride))
    }
    guard let ctx = nativeGameQueue else { return -1 }
    let rc = ag_bridge_init(ctx, seed, vw, vh)
    if rc != -3 { return rc }
    _ = ag_bridge_close(ctx)
    nativeGameQueue = nil
  }
  return -3
}

// Typed Alien-S leaves (ext/game/native/ag_apple_host_s.als, which has the build commands). A byte length follows each buffer.
@_silgen_name("ag_apple_parse") func ag_apple_parse(_ dl: UnsafePointer<UInt8>, _ dlLen: Int64, _ st: UnsafeMutableRawPointer, _ stLen: Int64, _ verts: UnsafeMutableRawPointer, _ vertsLen: Int64) -> Int64
@_silgen_name("ag_apple_input") func ag_apple_input(_ agin: UnsafeMutablePointer<UInt8>, _ aginLen: Int64, _ tick: Int64, _ down: Int64, _ vw: Int64, _ vh: Int64, _ x: Float, _ y: Float) -> Int64
@_silgen_name("ag_apple_override") func ag_apple_override(_ agov: UnsafeMutablePointer<UInt8>, _ agovLen: Int64, _ gen: Int64) -> Int64
@_silgen_name("ag_apple_voice_trigger") func ag_apple_voice_trigger(_ voice: UnsafeMutableRawPointer, _ voiceLen: Int64, _ sfx: Int64) -> Int64
@_silgen_name("ag_apple_voice_render") func ag_apple_voice_render(_ voice: UnsafeMutableRawPointer, _ voiceLen: Int64, _ abl: UnsafeRawPointer, _ ablLen: Int64, _ frames: Int64, _ rate: Float) -> Int64

private let kAgdlMetalSource = """
#include <metal_stdlib>
using namespace metal;
struct AgLightUniform { float lx, ly, lr, lg, lb, enabled; };
struct VOut { float4 pos [[position]]; float2 ndc; float4 col; };
vertex VOut agdl_vs(uint vid [[vertex_id]], const device float *buf [[buffer(0)]]) {
  uint o = vid * 7;
  return VOut{ float4(buf[o], buf[o+1], buf[o+2], 1.0), float2(buf[o], buf[o+1]), float4(buf[o+3], buf[o+4], buf[o+5], buf[o+6]) };
}
fragment float4 agdl_fs(VOut in [[stage_in]], constant AgLightUniform &u [[buffer(1)]]) {
  float3 c = in.col.rgb;
  if (u.enabled > 0.5) {
    float2 d = in.ndc - float2(u.lx, u.ly);
    c = min(float3(1.0), c + float3(u.lr, u.lg, u.lb) * (0.42 / (1.0 + 3.2 * dot(d, d))));
  }
  return float4(c, in.col.a);
}
"""

final class AlienMetalViewController: UIViewController, MTKViewDelegate {
  private var mtkView: MTKView!
  private var device: MTLDevice!
  private var queue: MTLCommandQueue!
  private var depthPipe: MTLRenderPipelineState!
  private var alphaPipe: MTLRenderPipelineState!
  private var addPipe: MTLRenderPipelineState!
  private var depthStateOn: MTLDepthStencilState!
  private var depthStateOff: MTLDepthStencilState!
  private var hudLabel: UILabel!
  private var mutBtn: UIButton!
  private var gameSeg: UISegmentedControl!
  private var audioEngine: AVAudioEngine?
  private let synthState = NativeSynthState()
  private var activeGame: Int = 2 // 0=Hyperion 3D, 1=Aether Drift 3D, 2=Void Sentinel 3D
  private let games: [(seg: String, name: String, seed: Int32)] = [
    ("HYP", "HYPERION 3D", 20263002), ("AETHER", "AETHER DRIFT", 20268001), ("SENTINEL", "VOID SENTINEL", 20269001)] // seed%3 == 0, 1, 2
  private var dlBuf = [UInt8](repeating: 0, count: 131072)
  private var aginBuf = [UInt8](repeating: 0, count: 64)
  private var agovBuf = [UInt8](repeating: 0, count: 528)
  // Parsed frame record: light uniform at 0, clear color at 24, four stream counts at 36, triangles at 52, sound at 56, no light at 88.
  private let frame = UnsafeMutableRawPointer.allocate(byteCount: 112, alignment: 8)
  // Backdrop, depth, alpha and additive vertices: 7 floats each, 49152 per stream.
  private let streamLen = 49152 * 28
  private let verts = UnsafeMutableRawPointer.allocate(byteCount: 4 * 49152 * 28, alignment: 16)
  private var tick: UInt32 = 0
  private var mutGen: UInt32 = 0
  private var ptrX: Float = 195
  private var ptrY: Float = 620
  private var ptrDown: Bool = false
  private let vw: Int32 = 390
  private let vh: Int32 = 844

  deinit { frame.deallocate(); verts.deallocate() }

  override func viewDidLoad() {
    super.viewDidLoad()
    func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor { UIColor(red: r, green: g, blue: b, alpha: a) }
    func mono(_ size: CGFloat, _ weight: UIFont.Weight = .bold) -> UIFont { UIFont.monospacedSystemFont(ofSize: size, weight: weight) }
    func style(_ v: UIView, _ bg: UIColor, _ radius: CGFloat = 0, _ border: UIColor? = nil) {
      v.translatesAutoresizingMaskIntoConstraints = false
      v.backgroundColor = bg
      if let b = border { v.layer.cornerRadius = radius; v.layer.borderWidth = 1; v.layer.borderColor = b.cgColor }
      view.addSubview(v)
    }
    view.backgroundColor = rgb(0.02, 0.04, 0.09)
    guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else { fatalError("Metal device unavailable") }
    device = dev; queue = q

    mtkView = MTKView(frame: view.bounds, device: device)
    mtkView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    mtkView.colorPixelFormat = .bgra8Unorm
    mtkView.depthStencilPixelFormat = .depth32Float
    mtkView.clearDepth = 1.0
    mtkView.preferredFramesPerSecond = 60
    mtkView.delegate = self
    view.addSubview(mtkView)

    let lib = try! device.makeLibrary(source: kAgdlMetalSource, options: nil)
    let vs = lib.makeFunction(name: "agdl_vs")!, fs = lib.makeFunction(name: "agdl_fs")!
    func pipe(additive: Bool, opaqueDepth: Bool) -> MTLRenderPipelineState {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = vs; d.fragmentFunction = fs
      d.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat
      let ca: MTLRenderPipelineColorAttachmentDescriptor = d.colorAttachments[0]
      ca.pixelFormat = mtkView.colorPixelFormat
      ca.isBlendingEnabled = !opaqueDepth
      if !opaqueDepth {
        ca.rgbBlendOperation = .add; ca.alphaBlendOperation = .add
        ca.sourceRGBBlendFactor = .sourceAlpha; ca.destinationRGBBlendFactor = additive ? .one : .oneMinusSourceAlpha
        ca.sourceAlphaBlendFactor = .one; ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
      }
      return try! device.makeRenderPipelineState(descriptor: d)
    }
    func depth(_ cmp: MTLCompareFunction, _ write: Bool) -> MTLDepthStencilState {
      let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = cmp; d.isDepthWriteEnabled = write
      return device.makeDepthStencilState(descriptor: d)!
    }
    depthPipe = pipe(additive: false, opaqueDepth: true)
    alphaPipe = pipe(additive: false, opaqueDepth: false)
    addPipe = pipe(additive: true, opaqueDepth: false)
    depthStateOn = depth(.lessEqual, true)
    depthStateOff = depth(.always, false)

    hudLabel = UILabel()
    hudLabel.font = mono(11); hudLabel.textColor = rgb(0.35, 0.96, 1.0)
    hudLabel.layer.masksToBounds = true; hudLabel.textAlignment = .center
    style(hudLabel, rgb(0.03, 0.07, 0.14, 0.82), 10, rgb(0.22, 0.74, 0.97, 0.55))

    mutBtn = UIButton(type: .system)
    mutBtn.titleLabel?.font = mono(11)
    mutBtn.setTitleColor(rgb(1.0, 0.45, 0.90), for: .normal)
    mutBtn.addTarget(self, action: #selector(toggleMutator), for: .touchUpInside)
    style(mutBtn, rgb(0.14, 0.04, 0.18, 0.86), 12, rgb(0.96, 0.36, 0.85, 0.72))

    gameSeg = UISegmentedControl(items: games.map { $0.seg })
    gameSeg.selectedSegmentIndex = activeGame
    gameSeg.selectedSegmentTintColor = rgb(0.08, 0.72, 0.56, 0.92)
    gameSeg.setTitleTextAttributes([.foregroundColor: rgb(0.75, 0.88, 1), .font: mono(10)], for: .normal)
    gameSeg.setTitleTextAttributes([.foregroundColor: rgb(0.02, 0.06, 0.12), .font: mono(10, .heavy)], for: .selected)
    gameSeg.addTarget(self, action: #selector(onSwitchGame), for: .valueChanged)
    style(gameSeg, rgb(0.04, 0.08, 0.16, 0.88))

    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      hudLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      hudLabel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -14),
      hudLabel.heightAnchor.constraint(equalToConstant: 30),
      gameSeg.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 10),
      gameSeg.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
      gameSeg.heightAnchor.constraint(equalToConstant: 28),
      mutBtn.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -10),
      mutBtn.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
      mutBtn.heightAnchor.constraint(equalToConstant: 28)
    ])

    setupNativeAudio()
    bootSelectedGame()
    mtkView.isPaused = false
    mtkView.enableSetNeedsDisplay = false
  }

  private func setupNativeAudio() {
    let eng = AVAudioEngine()
    let sr = max(44100.0, eng.outputNode.inputFormat(forBus: 0).sampleRate)
    guard let fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sr, channels: 2, interleaved: false) else { return }
    let synth = self.synthState
    let src = AVAudioSourceNode(format: fmt) { isSilence, _, frameCount, audioBufferList -> OSStatus in
      synth.render(frameCount: Int(frameCount), sampleRate: Float(sr), abl: UnsafeMutableAudioBufferListPointer(audioBufferList), isSilence: isSilence)
    }
    eng.attach(src)
    eng.connect(src, to: eng.mainMixerNode, format: fmt)
    try? eng.start()
    audioEngine = eng
  }

  private func setMutator(_ gen: UInt32) {
    mutGen = gen
    mutBtn.setTitle("  AGOV GEN \(gen)  ", for: .normal)
  }

  private func bootSelectedGame() {
    tick = 0
    let game = games[activeGame]
    let r1 = startNativeGame(seed: game.seed, vw: vw, vh: vh)
    hudLabel.text = "  ARM64 METAL | \(game.name) | init=\(r1)  "
    for _ in 0..<45 { stepSim() }
    setMutator(1)
    for _ in 0..<30 { stepSim() }
  }

  @objc private func onSwitchGame() {
    activeGame = max(0, min(games.count - 1, gameSeg.selectedSegmentIndex))
    bootSelectedGame()
  }

  @objc private func toggleMutator() { setMutator(mutGen == 0 ? 1 : 0) }

  private func stepSim() {
    tick &+= 1
    _ = ag_apple_input(&aginBuf, 64, Int64(tick), ptrDown ? 1 : 0, Int64(vw), Int64(vh), ptrX, ptrY)
    let ovrLen: Int32 = mutGen > 0 ? 528 : 0
    if ovrLen > 0 { _ = ag_apple_override(&agovBuf, 528, Int64(mutGen)) }
    _ = aginBuf.withUnsafeBufferPointer { ip in
      agovBuf.withUnsafeBufferPointer { op in
        withNativeGame {
          ovrLen > 0
            ? ag_bridge_step_ovr($0, ip.baseAddress!, 64, op.baseAddress!, ovrLen, 16667)
            : ag_bridge_step($0, ip.baseAddress!, 64, 16667)
        }
      }
    }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard let t = touches.first else { return }
    let pt = t.location(in: view)
    ptrX = Float(pt.x / max(1, view.bounds.width)) * Float(vw)
    ptrY = Float(pt.y / max(1, view.bounds.height)) * Float(vh)
    ptrDown = true
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { touchesBegan(touches, with: event) }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { ptrDown = false }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { ptrDown = false }

  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

  func draw(in view: MTKView) {
    stepSim()
    let nBytes = dlBuf.withUnsafeMutableBufferPointer { p in
      withNativeGame { ag_bridge_render($0, p.baseAddress!, Int32(p.count)) }
    }
    if nBytes < 40 || Int(nBytes) > dlBuf.count {
      hudLabel.text = "  NATIVE ARM64 | METAL | renderRc=\(nBytes)  "
      return
    }
    guard ag_apple_parse(dlBuf, Int64(nBytes), frame, 112, verts, Int64(4 * streamLen)) >= 0 else { return }
    func word(_ off: Int) -> UInt32 { frame.load(fromByteOffset: off, as: UInt32.self) }
    func level(_ off: Int) -> Double { Double(frame.load(fromByteOffset: off, as: Float.self)) }
    synthState.trigger(sfx: word(56))
    hudLabel.text = "  METAL Z32 | \(games[activeGame].name) | GEN \(mutGen) | T\(tick) | \(word(52))T  "

    guard let pass = view.currentRenderPassDescriptor,
          let drawable = view.currentDrawable,
          let cmd = queue.makeCommandBuffer() else { return }
    let ca: MTLRenderPassColorAttachmentDescriptor = pass.colorAttachments[0]
    ca.clearColor = MTLClearColor(red: level(24), green: level(28), blue: level(32), alpha: 1.0)
    ca.loadAction = .clear; ca.storeAction = .store
    let da: MTLRenderPassDepthAttachmentDescriptor = pass.depthAttachment
    da.clearDepth = 1.0; da.loadAction = .clear; da.storeAction = .dontCare
    guard let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

    // Pass 0: backdrop sky gradient; 1: opaque 3D triangles with hardware depth32Float Z-buffer + dynamic
    // point light; 2: translucent / legacy 2D & 3D geometry over Z-buffered geometry; 3: additive glow.
    let passes: [(MTLRenderPipelineState, MTLDepthStencilState)] = [
      (alphaPipe, depthStateOff), (depthPipe, depthStateOn), (alphaPipe, depthStateOff), (addPipe, depthStateOff)]
    for (i, (pipe, depthState)) in passes.enumerated() where word(36 + 4 * i) > 0 {
      let count = Int(word(36 + 4 * i))
      enc.setRenderPipelineState(pipe)
      enc.setDepthStencilState(depthState)
      enc.setFragmentBytes(frame + (i == 1 ? 0 : 88), length: 24, index: 1)
      if let vb = device.makeBuffer(bytes: verts + i * streamLen, length: count * 28, options: .storageModeShared) {
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
      }
    }
    enc.endEncoding()
    cmd.present(drawable)
    cmd.commit()
  }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
  var window: UIWindow?
  func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    let w = UIWindow(frame: UIScreen.main.bounds)
    w.rootViewController = AlienMetalViewController()
    w.makeKeyAndVisible()
    window = w
    return true
  }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
