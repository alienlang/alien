// ext/game/ios/DemoApp/AlienGamesMetalApp.swift -- Native UIKit + Apple Metal iOS .app
// linking pure-Alien arm64 Hyperion 3D v2 directly via CAlienGameABI (zero WebView).

import UIKit
import Metal
import MetalKit
import AVFoundation
import Darwin
import os.lock

// Lock-guarded FM synth state shared cleanly between main thread and CoreAudio real-time thread
// without capturing the UIViewController inside the audio render callback.
// Heap-allocates os_unfair_lock_s to guarantee address stability under Swift exclusivity rules.
final class NativeSynthState {
  private let lock: UnsafeMutablePointer<os_unfair_lock_s>
  private var freq: Float = 0
  private var env: Float = 0
  private var phase: Float = 0
  private var triggerGen: UInt64 = 0

  init() {
    lock = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
    lock.initialize(to: os_unfair_lock_s())
  }

  deinit {
    lock.deinitialize(count: 1)
    lock.deallocate()
  }

  func trigger(freqHz: Float) {
    guard freqHz.isFinite && freqHz > 0 else { return }
    os_unfair_lock_lock(lock)
    freq = min(max(freqHz, 80.0), 8000.0)
    env = 0.7
    triggerGen &+= 1
    os_unfair_lock_unlock(lock)
  }

  func render(frameCount: Int, sampleRate: Float, abl: UnsafeMutableAudioBufferListPointer) {
    guard frameCount > 0 else { return }
    os_unfair_lock_lock(lock)
    let f = freq; var e = env; var ph = phase; let gen = triggerGen
    os_unfair_lock_unlock(lock)
    if e <= 0.001 || !f.isFinite || !e.isFinite || !ph.isFinite {
      for buf in abl {
        let cap = min(frameCount, Int(buf.mDataByteSize) / MemoryLayout<Float>.stride)
        if cap > 0, let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
          for i in 0..<cap { ptr[i] = 0 }
        }
      }
      return
    }
    let invSr = 2.0 * Float.pi / max(8000.0, sampleRate.isFinite ? sampleRate : 44100.0)
    let twoPi = 2.0 * Float.pi
    for i in 0..<frameCount {
      ph += f * invSr
      if ph >= twoPi { ph = fmodf(ph, twoPi) }
      let s = sinf(ph + 0.45 * sinf(ph * 2.0)) * e * 0.18
      e *= 0.9992
      for buf in abl {
        let cap = Int(buf.mDataByteSize) / MemoryLayout<Float>.stride
        if i < cap, let ptr = buf.mData?.assumingMemoryBound(to: Float.self) { ptr[i] = s }
      }
    }
    os_unfair_lock_lock(lock)
    if triggerGen == gen {
      env = e; phase = ph
    }
    os_unfair_lock_unlock(lock)
  }
}

// Dedicated-thread native serve-loop bridge (ext/game/ios/DemoApp/ag_native_bridge.c)
@_silgen_name("ag_bridge_init") func ag_bridge_init(_ seed: Int32, _ vw: Int32, _ vh: Int32) -> Int32
@_silgen_name("ag_bridge_step") func ag_bridge_step(_ inPtr: UnsafePointer<UInt8>, _ inLen: Int32, _ dtUs: Int32) -> Int32
@_silgen_name("ag_bridge_step_ovr") func ag_bridge_step_ovr(_ inPtr: UnsafePointer<UInt8>, _ inLen: Int32, _ ovrPtr: UnsafePointer<UInt8>, _ ovrLen: Int32, _ dtUs: Int32) -> Int32
@_silgen_name("ag_bridge_render") func ag_bridge_render(_ outPtr: UnsafeMutablePointer<UInt8>, _ outCap: Int32) -> Int32

struct AgVertex {
  var x: Float
  var y: Float
  var z: Float
  var r: Float
  var g: Float
  var b: Float
  var a: Float
}

struct AgLightUniform {
  var lx: Float
  var ly: Float
  var lr: Float
  var lg: Float
  var lb: Float
  var enabled: Float
}

private let kAgdlMetalSource = """
#include <metal_stdlib>
using namespace metal;
struct AgLightUniform {
  float lx; float ly;
  float lr; float lg; float lb;
  float enabled;
};
struct VOut {
  float4 pos [[position]];
  float2 ndc;
  float4 col;
};
vertex VOut agdl_vs(uint vid [[vertex_id]], const device float *buf [[buffer(0)]]) {
  uint o = vid * 7;
  VOut out;
  out.pos = float4(buf[o], buf[o+1], buf[o+2], 1.0);
  out.ndc = float2(buf[o], buf[o+1]);
  out.col = float4(buf[o+3], buf[o+4], buf[o+5], buf[o+6]);
  return out;
}
fragment float4 agdl_fs(VOut in [[stage_in]], constant AgLightUniform &u [[buffer(1)]]) {
  float3 c = in.col.rgb;
  if (u.enabled > 0.5) {
    float2 d = in.ndc - float2(u.lx, u.ly);
    float att = 1.0 / (1.0 + 3.2 * dot(d, d));
    c = min(float3(1.0), c + float3(u.lr, u.lg, u.lb) * (0.42 * att));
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
  private let gameNames = ["HYPERION 3D", "AETHER DRIFT", "VOID SENTINEL"]
  private let gameSeeds: [Int32] = [20263002, 20268001, 20269001] // %3 == 0, 1, 2
  private var dlBuf = [UInt8](repeating: 0, count: 131072)
  private var aginBuf = [UInt8](repeating: 0, count: 64)
  private var agovBuf = [UInt8](repeating: 0, count: 528)
  private var bgVerts: [AgVertex] = []
  private var depthVerts: [AgVertex] = []
  private var alphaVerts: [AgVertex] = []
  private var addVerts: [AgVertex] = []
  private let maxVertsPerPass = 49152
  private var tick: UInt32 = 0
  private var mutGen: UInt32 = 0
  private var ptrX: Float = 195
  private var ptrY: Float = 620
  private var ptrDown: Bool = false
  private let vw: Int32 = 390
  private let vh: Int32 = 844

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = UIColor(red: 0.02, green: 0.04, blue: 0.09, alpha: 1)

    guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else {
      fatalError("Metal device unavailable")
    }
    device = dev
    queue = q

    mtkView = MTKView(frame: view.bounds, device: device)
    mtkView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    mtkView.colorPixelFormat = .bgra8Unorm
    mtkView.depthStencilPixelFormat = .depth32Float
    mtkView.clearDepth = 1.0
    mtkView.preferredFramesPerSecond = 60
    mtkView.delegate = self
    view.addSubview(mtkView)

    let lib = try! device.makeLibrary(source: kAgdlMetalSource, options: nil)
    let vs = lib.makeFunction(name: "agdl_vs")!
    let fs = lib.makeFunction(name: "agdl_fs")!

    func buildPipe(additive: Bool, opaqueDepth: Bool) -> MTLRenderPipelineState {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = vs
      d.fragmentFunction = fs
      d.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
      d.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat
      d.colorAttachments[0].isBlendingEnabled = !opaqueDepth
      if !opaqueDepth {
        d.colorAttachments[0].rgbBlendOperation = .add
        d.colorAttachments[0].alphaBlendOperation = .add
        d.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        d.colorAttachments[0].destinationRGBBlendFactor = additive ? .one : .oneMinusSourceAlpha
        d.colorAttachments[0].sourceAlphaBlendFactor = .one
        d.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
      }
      return try! device.makeRenderPipelineState(descriptor: d)
    }
    depthPipe = buildPipe(additive: false, opaqueDepth: true)
    alphaPipe = buildPipe(additive: false, opaqueDepth: false)
    addPipe = buildPipe(additive: true, opaqueDepth: false)

    let dsOn = MTLDepthStencilDescriptor()
    dsOn.depthCompareFunction = .lessEqual
    dsOn.isDepthWriteEnabled = true
    depthStateOn = device.makeDepthStencilState(descriptor: dsOn)!

    let dsOff = MTLDepthStencilDescriptor()
    dsOff.depthCompareFunction = .always
    dsOff.isDepthWriteEnabled = false
    depthStateOff = device.makeDepthStencilState(descriptor: dsOff)!

    hudLabel = UILabel()
    hudLabel.translatesAutoresizingMaskIntoConstraints = false
    hudLabel.font = UIFont.monospacedSystemFont(ofSize: 11, weight: .bold)
    hudLabel.textColor = UIColor(red: 0.35, green: 0.96, blue: 1.0, alpha: 1.0)
    hudLabel.backgroundColor = UIColor(red: 0.03, green: 0.07, blue: 0.14, alpha: 0.82)
    hudLabel.layer.cornerRadius = 10
    hudLabel.layer.masksToBounds = true
    hudLabel.layer.borderWidth = 1
    hudLabel.layer.borderColor = UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.55).cgColor
    hudLabel.textAlignment = .center
    hudLabel.text = "  NATIVE ARM64 · APPLE METAL · HYPERION 3D v2  "
    view.addSubview(hudLabel)
    NSLayoutConstraint.activate([
      hudLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      hudLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -14),
      hudLabel.heightAnchor.constraint(equalToConstant: 30)
    ])

    mutBtn = UIButton(type: .system)
    mutBtn.translatesAutoresizingMaskIntoConstraints = false
    mutBtn.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: 11, weight: .bold)
    mutBtn.setTitle("  LIVE AGOV: GEN 0  ", for: .normal)
    mutBtn.setTitleColor(UIColor(red: 1.0, green: 0.45, blue: 0.90, alpha: 1.0), for: .normal)
    mutBtn.backgroundColor = UIColor(red: 0.14, green: 0.04, blue: 0.18, alpha: 0.86)
    mutBtn.layer.cornerRadius = 12
    mutBtn.layer.borderWidth = 1
    mutBtn.layer.borderColor = UIColor(red: 0.96, green: 0.36, blue: 0.85, alpha: 0.72).cgColor
    mutBtn.addTarget(self, action: #selector(toggleMutator), for: .touchUpInside)
    view.addSubview(mutBtn)

    gameSeg = UISegmentedControl(items: ["HYP", "AETHER", "SENTINEL"])
    gameSeg.selectedSegmentIndex = activeGame
    gameSeg.translatesAutoresizingMaskIntoConstraints = false
    gameSeg.backgroundColor = UIColor(red: 0.04, green: 0.08, blue: 0.16, alpha: 0.88)
    gameSeg.selectedSegmentTintColor = UIColor(red: 0.08, green: 0.72, blue: 0.56, alpha: 0.92)
    gameSeg.setTitleTextAttributes([.foregroundColor: UIColor(red: 0.75, green: 0.88, blue: 1.0, alpha: 1), .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .bold)], for: .normal)
    gameSeg.setTitleTextAttributes([.foregroundColor: UIColor(red: 0.02, green: 0.06, blue: 0.12, alpha: 1), .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .heavy)], for: .selected)
    gameSeg.addTarget(self, action: #selector(onSwitchGame), for: .valueChanged)
    view.addSubview(gameSeg)

    NSLayoutConstraint.activate([
      gameSeg.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),
      gameSeg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
      gameSeg.heightAnchor.constraint(equalToConstant: 28),
      mutBtn.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
      mutBtn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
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
    let src = AVAudioSourceNode(format: fmt) { _, _, frameCount, audioBufferList -> OSStatus in
      synth.render(frameCount: Int(frameCount), sampleRate: Float(sr), abl: UnsafeMutableAudioBufferListPointer(audioBufferList))
      return noErr
    }
    eng.attach(src)
    eng.connect(src, to: eng.mainMixerNode, format: fmt)
    try? eng.start()
    audioEngine = eng
  }

  private func bootSelectedGame() {
    tick = 0
    let seed = gameSeeds[activeGame]
    let r1 = ag_bridge_init(seed, vw, vh)
    hudLabel.text = "  ARM64 METAL · \(gameNames[activeGame]) · init=\(r1)  "
    for _ in 0..<45 { stepSim() }
    mutGen = 1
    mutBtn.setTitle("  AGOV GEN 1  ", for: .normal)
    for _ in 0..<30 { stepSim() }
  }

  @objc private func onSwitchGame() {
    activeGame = max(0, min(2, gameSeg.selectedSegmentIndex))
    bootSelectedGame()
  }

  @objc private func toggleMutator() {
    mutGen = (mutGen == 0) ? 1 : 0
    mutBtn.setTitle(mutGen > 0 ? "  AGOV GEN \(mutGen)  " : "  AGOV GEN 0  ", for: .normal)
  }

  private func writeF64(_ buf: inout [UInt8], _ off: Int, _ v: Double) {
    let u = v.bitPattern
    for k in 0..<8 { buf[off + k] = UInt8((u >> (k * 8)) & 0xff) }
  }

  private func buildHyperWarpAgov() {
    for i in 0..<528 { agovBuf[i] = 0 }
    writeU32(&agovBuf, 0, 0x564F4741) // "AGOV"
    agovBuf[4] = 1; agovBuf[6] = 1    // v1, HAS_PARAMS
    writeU32(&agovBuf, 8, mutGen)
    let vals: [Double] = [30.0, 0.54, 215.0, 1.15, 3.8, 5.0, 1.1, 1.6, 2.1, 2.0, 1.2, 1.8, 4.2, 2.2, 1.35, 1.5]
    for i in 0..<vals.count { writeF64(&agovBuf, 16 + i * 8, vals[i]) }
  }

  private func writeU32(_ buf: inout [UInt8], _ off: Int, _ v: UInt32) {
    buf[off] = UInt8(v & 0xff)
    buf[off+1] = UInt8((v >> 8) & 0xff)
    buf[off+2] = UInt8((v >> 16) & 0xff)
    buf[off+3] = UInt8((v >> 24) & 0xff)
  }

  private func writeF32(_ buf: inout [UInt8], _ off: Int, _ v: Float) {
    writeU32(&buf, off, v.bitPattern)
  }

  private func stepSim() {
    tick &+= 1
    for i in 0..<64 { aginBuf[i] = 0 }
    writeU32(&aginBuf, 0, 0x4E494741) // "AGIN"
    aginBuf[4] = 1
    let kd: UInt32 = ptrDown ? 16 : (((tick % 90) < 45) ? 8 : 4)
    let kp: UInt32 = ((tick % 18) == 0) ? 16 : 0
    writeU32(&aginBuf, 8, kd)
    writeU32(&aginBuf, 12, kp)
    let sx = ptrDown ? ptrX : (195.0 + sinf(Float(tick) * 0.05) * 90.0)
    writeF32(&aginBuf, 16, sx)
    writeF32(&aginBuf, 20, ptrY)
    writeU32(&aginBuf, 24, ptrDown ? 1 : 0)
    writeU32(&aginBuf, 28, UInt32(vw))
    writeU32(&aginBuf, 32, UInt32(vh))
    writeU32(&aginBuf, 36, 65536)
    if mutGen > 0 {
      buildHyperWarpAgov()
      _ = aginBuf.withUnsafeBufferPointer { ip in
        agovBuf.withUnsafeBufferPointer { op in
          ag_bridge_step_ovr(ip.baseAddress!, 64, op.baseAddress!, 528, 16667)
        }
      }
    } else {
      _ = aginBuf.withUnsafeBufferPointer { p in
        ag_bridge_step(p.baseAddress!, 64, 16667)
      }
    }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    if let t = touches.first {
      let pt = t.location(in: view)
      ptrX = Float(pt.x / max(1, view.bounds.width)) * Float(vw)
      ptrY = Float(pt.y / max(1, view.bounds.height)) * Float(vh)
      ptrDown = true
    }
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    touchesBegan(touches, with: event)
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { ptrDown = false }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { ptrDown = false }

  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

  @inline(__always) private func rdU32(_ off: Int) -> UInt32 {
    return UInt32(dlBuf[off]) | (UInt32(dlBuf[off+1]) << 8) | (UInt32(dlBuf[off+2]) << 16) | (UInt32(dlBuf[off+3]) << 24)
  }

  @inline(__always) private func rdF32(_ off: Int) -> Float {
    return Float(bitPattern: rdU32(off))
  }

  @inline(__always) private func unpack(_ u: UInt32) -> (Float, Float, Float, Float) {
    return (Float((u >> 24) & 255) / 255.0, Float((u >> 16) & 255) / 255.0, Float((u >> 8) & 255) / 255.0, Float(u & 255) / 255.0)
  }

  @inline(__always) private func ndc(_ x: Float, _ y: Float, _ fw: Float, _ fh: Float) -> (Float, Float) {
    return ((x / fw) * 2.0 - 1.0, 1.0 - (y / fh) * 2.0)
  }

  private func pushBgQuad(_ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ x3: Float, _ y3: Float, _ col: (Float, Float, Float, Float), _ fw: Float, _ fh: Float) {
    if bgVerts.count + 6 > maxVertsPerPass { return }
    guard x0.isFinite && y0.isFinite && x1.isFinite && y1.isFinite && x2.isFinite && y2.isFinite && x3.isFinite && y3.isFinite else { return }
    let p0 = ndc(x0, y0, fw, fh), p1 = ndc(x1, y1, fw, fh), p2 = ndc(x2, y2, fw, fh), p3 = ndc(x3, y3, fw, fh)
    let v0 = AgVertex(x: p0.0, y: p0.1, z: 0, r: col.0, g: col.1, b: col.2, a: col.3)
    let v1 = AgVertex(x: p1.0, y: p1.1, z: 0, r: col.0, g: col.1, b: col.2, a: col.3)
    let v2 = AgVertex(x: p2.0, y: p2.1, z: 0, r: col.0, g: col.1, b: col.2, a: col.3)
    let v3 = AgVertex(x: p3.0, y: p3.1, z: 0, r: col.0, g: col.1, b: col.2, a: col.3)
    bgVerts.append(v0); bgVerts.append(v1); bgVerts.append(v2)
    bgVerts.append(v0); bgVerts.append(v2); bgVerts.append(v3)
  }

  private func pushTri(_ additive: Bool, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ col: (Float, Float, Float, Float), _ fw: Float, _ fh: Float, _ z16: UInt32 = 0) {
    if col.3 <= 0.004 || !fw.isFinite || !fh.isFinite || fw < 1.0 || fh < 1.0 { return }
    guard x0.isFinite && y0.isFinite && x1.isFinite && y1.isFinite && x2.isFinite && y2.isFinite else { return }
    let p0 = ndc(x0, y0, fw, fh), p1 = ndc(x1, y1, fw, fh), p2 = ndc(x2, y2, fw, fh)
    guard p0.0.isFinite && p0.1.isFinite && p1.0.isFinite && p1.1.isFinite && p2.0.isFinite && p2.1.isFinite else { return }
    let isDepthOpaque = !additive && z16 > 0 && col.3 >= 0.985
    let z: Float = isDepthOpaque ? (Float(min(65535, z16)) / 65535.0) * 0.96 + 0.02 : 0.0
    let v0 = AgVertex(x: p0.0, y: p0.1, z: z, r: col.0, g: col.1, b: col.2, a: col.3)
    let v1 = AgVertex(x: p1.0, y: p1.1, z: z, r: col.0, g: col.1, b: col.2, a: col.3)
    let v2 = AgVertex(x: p2.0, y: p2.1, z: z, r: col.0, g: col.1, b: col.2, a: col.3)
    if additive {
      if addVerts.count + 3 <= maxVertsPerPass { addVerts.append(v0); addVerts.append(v1); addVerts.append(v2) }
    } else if isDepthOpaque {
      if depthVerts.count + 3 <= maxVertsPerPass { depthVerts.append(v0); depthVerts.append(v1); depthVerts.append(v2) }
    } else {
      if alphaVerts.count + 3 <= maxVertsPerPass { alphaVerts.append(v0); alphaVerts.append(v1); alphaVerts.append(v2) }
    }
  }

  private func pushQuad(_ additive: Bool, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ x3: Float, _ y3: Float, _ col: (Float, Float, Float, Float), _ fw: Float, _ fh: Float) {
    pushTri(additive, x0, y0, x1, y1, x2, y2, col, fw, fh)
    pushTri(additive, x0, y0, x2, y2, x3, y3, col, fw, fh)
  }

  private func pushLine(_ additive: Bool, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ lw: Float, _ col: (Float, Float, Float, Float), _ fw: Float, _ fh: Float) {
    guard x0.isFinite && y0.isFinite && x1.isFinite && y1.isFinite && lw.isFinite else { return }
    let dx = x1 - x0, dy = y1 - y0
    let len = hypotf(dx, dy)
    guard len.isFinite && len >= 0.001 else { return }
    let nx = (-dy / len) * (lw * 0.5), ny = (dx / len) * (lw * 0.5)
    pushQuad(additive, x0 - nx, y0 - ny, x1 - nx, y1 - ny, x1 + nx, y1 + ny, x0 + nx, y0 + ny, col, fw, fh)
  }

  private func pushDisc(_ additive: Bool, _ cx: Float, _ cy: Float, _ r: Float, _ segs: Int, _ col: (Float, Float, Float, Float), _ fw: Float, _ fh: Float) {
    guard segs > 0 && cx.isFinite && cy.isFinite && r.isFinite && r > 0 else { return }
    let step = (2.0 * Float.pi) / Float(segs)
    for k in 0..<segs {
      let a0 = Float(k) * step, a1 = Float(k + 1) * step
      pushTri(additive, cx, cy, cx + cosf(a0) * r, cy + sinf(a0) * r, cx + cosf(a1) * r, cy + sinf(a1) * r, col, fw, fh)
    }
  }

  func draw(in view: MTKView) {
    stepSim()
    let nBytes = dlBuf.withUnsafeMutableBufferPointer { p in ag_bridge_render(p.baseAddress!, Int32(p.count)) }
    if nBytes < 40 || Int(nBytes) > dlBuf.count {
      hudLabel.text = "  NATIVE ARM64 · METAL · renderRc=\(nBytes)  "
      return
    }
    if rdU32(0) != 0x4C444741 { return } // "AGDL"
    let totalHdr = Int(rdU32(12))
    if totalHdr < 40 || totalHdr > Int(nBytes) || (totalHdr & 3) != 0 { return }

    let limit = totalHdr
    let cmdCount = min(Int(rdU32(8)), 4096)
    let rawW = rdU32(16), rawH = rdU32(20)
    let fw = Float((rawW >= 1 && rawW <= 8192) ? rawW : 1)
    let fh = Float((rawH >= 1 && rawH <= 8192) ? rawH : 1)

    bgVerts.removeAll(keepingCapacity: true)
    depthVerts.removeAll(keepingCapacity: true)
    alphaVerts.removeAll(keepingCapacity: true)
    addVerts.removeAll(keepingCapacity: true)

    var clearCol = MTLClearColor(red: 0.03, green: 0.05, blue: 0.12, alpha: 1.0)
    var bgTop: (Float, Float, Float, Float)? = nil
    var bgBot: (Float, Float, Float, Float)? = nil
    var off = 40
    var triCount = 0
    var lightBestR: Float = 0
    var lightUni = AgLightUniform(lx: 0.0, ly: 0.2, lr: 0.3, lg: 0.9, lb: 1.0, enabled: 0.0)

    for _ in 0..<cmdCount {
      if off + 4 > limit { break }
      let hdr = rdU32(off)
      let op = hdr & 255
      let a = (hdr >> 8) & 255
      let b = (hdr >> 16) & 65535
      let additive = (a & 1) != 0

      if op == 12 {
        if off + 20 > limit { break }
        bgTop = unpack(rdU32(off + 4))
        bgBot = unpack(rdU32(off + 8))
        off += 20
      } else if op == 1 {
        if off + 8 > limit { break }
        let c = unpack(rdU32(off + 4))
        clearCol = MTLClearColor(red: Double(c.0), green: Double(c.1), blue: Double(c.2), alpha: 1.0)
        if let t = bgTop, let bt = bgBot {
          let steps = 8
          for k in 0..<steps {
            let f0 = Float(k) / Float(steps), f1 = Float(k + 1) / Float(steps), fm = (f0 + f1) * 0.5
            let col = (t.0 + (bt.0 - t.0) * fm, t.1 + (bt.1 - t.1) * fm, t.2 + (bt.2 - t.2) * fm, 1.0 as Float)
            pushBgQuad(0, f0 * fh, fw, f0 * fh, fw, f1 * fh, 0, f1 * fh, col, fw, fh)
          }
        }
        off += 8
      } else if op == 2 {
        if off + 28 > limit { break }
        let x = rdF32(off + 4), y = rdF32(off + 8), w = rdF32(off + 12), h = rdF32(off + 16)
        pushQuad(additive, x, y, x + w, y, x + w, y + h, x, y + h, unpack(rdU32(off + 20)), fw, fh)
        off += 28
      } else if op == 3 {
        if off + 24 > limit { break }
        let cx = rdF32(off + 4), cy = rdF32(off + 8), r = max(1.0, rdF32(off + 12))
        let col = unpack(rdU32(off + 16))
        if additive {
          pushDisc(true, cx, cy, r * 2.2, 14, (col.0, col.1, col.2, col.3 * 0.24), fw, fh)
        }
        pushDisc(additive, cx, cy, r, 14, col, fw, fh)
        off += 24
      } else if op == 4 {
        if off + 28 > limit { break }
        let x0 = rdF32(off + 4), y0 = rdF32(off + 8), x1 = rdF32(off + 12), y1 = rdF32(off + 16)
        let lw = max(1.0, rdF32(off + 20)), col = unpack(rdU32(off + 24))
        if additive {
          pushLine(true, x0, y0, x1, y1, lw * 2.6, (col.0, col.1, col.2, col.3 * 0.26), fw, fh)
        }
        pushLine(additive, x0, y0, x1, y1, lw, col, fw, fh)
        off += 28
      } else if op == 5 {
        if off + 32 > limit { break }
        pushTri(additive, rdF32(off + 4), rdF32(off + 8), rdF32(off + 12), rdF32(off + 16), rdF32(off + 20), rdF32(off + 24), unpack(rdU32(off + 28)), fw, fh, b)
        triCount += 1
        off += 32
      } else if op == 6 {
        if b > 128 { break }
        let rec = 24 + Int((b + 3) & ~3)
        if off + rec > limit { break }
        off += rec
      } else if op == 7 {
        if off + 20 > limit { break }
        var s = rdU32(off + 4)
        if s == 0 { s = 0x13579bdf }
        let sy0 = rdF32(off + 8), px = rdF32(off + 12)
        if sy0.isFinite && px.isFinite {
          for _ in 0..<min(Int(b), 120) {
            s ^= s << 13; s ^= s >> 17; s ^= s << 5
            let sx = Float(s & 0xffff) / 65536.0 * fw
            s ^= s << 13; s ^= s >> 17; s ^= s << 5
            let d = 0.35 + Float(s & 255) / 255.0 * 0.95
            let sy = fmodf(Float((s >> 8) & 0xffff) / 65536.0 * fh + sy0 * d * px, fh)
            if sy.isFinite {
              let y = sy < 0 ? sy + fh : sy
              pushQuad(true, sx, y, sx + 1.8, y, sx + 1.8, y + 1.8, sx, y + 1.8, (0.75, 0.95, 1.0, 0.55), fw, fh)
            }
          }
        }
        off += 20
      } else if op == 8 {
        if off + 28 > limit { break }
        let cx = rdF32(off + 4), cy = rdF32(off + 8), rawROut = rdF32(off + 16)
        let cIn = unpack(rdU32(off + 20))
        if cx.isFinite && cy.isFinite && rawROut.isFinite {
          let rOut = max(2.0, rawROut)
          let lp = ndc(cx, cy, fw, fh)
          if rOut > lightBestR && lp.0.isFinite && lp.1.isFinite {
            lightBestR = rOut
            lightUni = AgLightUniform(lx: lp.0, ly: lp.1, lr: cIn.0, lg: cIn.1, lb: cIn.2, enabled: 1.0)
          }
          pushDisc(true, cx, cy, rOut, 18, (cIn.0, cIn.1, cIn.2, cIn.3 * 0.28), fw, fh)
          pushDisc(true, cx, cy, rOut * 0.52, 16, (cIn.0, cIn.1, cIn.2, cIn.3 * 0.45), fw, fh)
        }
        off += 28
      } else if op == 9 { if off + 36 > limit { break }; off += 36 }
      else if op == 10 {
        if off + 20 > limit { break }
        let sfxId = min(32, (hdr >> 8) & 255)
        if sfxId > 0 { synthState.trigger(freqHz: 220.0 + Float(sfxId) * 95.0) }
        off += 20
      }
      else if op == 11 { if off + 12 > limit { break }; off += 12 }
      else { break }
    }

    hudLabel.text = "  METAL Z32 · \(gameNames[activeGame]) · GEN \(mutGen) · T\(tick) · \(triCount)T  "

    guard let pass = view.currentRenderPassDescriptor,
          let drawable = view.currentDrawable,
          let cmd = queue.makeCommandBuffer() else { return }
    pass.colorAttachments[0].clearColor = clearCol
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    pass.depthAttachment.clearDepth = 1.0
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.storeAction = .dontCare
    guard let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

    var noLight = AgLightUniform(lx: 0, ly: 0, lr: 0, lg: 0, lb: 0, enabled: 0)

    // Pass 0: Backdrop sky gradient (depth off)
    if !bgVerts.isEmpty {
      enc.setRenderPipelineState(alphaPipe)
      enc.setDepthStencilState(depthStateOff)
      enc.setFragmentBytes(&noLight, length: MemoryLayout<AgLightUniform>.stride, index: 1)
      let len = bgVerts.count * MemoryLayout<AgVertex>.stride
      if let vb = device.makeBuffer(bytes: bgVerts, length: len, options: .storageModeShared) {
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: bgVerts.count)
      }
    }
    // Pass 1: Opaque 3D triangles with hardware depth32Float Z-buffer + dynamic point light
    if !depthVerts.isEmpty {
      enc.setRenderPipelineState(depthPipe)
      enc.setDepthStencilState(depthStateOn)
      enc.setFragmentBytes(&lightUni, length: MemoryLayout<AgLightUniform>.stride, index: 1)
      let len = depthVerts.count * MemoryLayout<AgVertex>.stride
      if let vb = device.makeBuffer(bytes: depthVerts, length: len, options: .storageModeShared) {
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: depthVerts.count)
      }
    }
    // Pass 2: Translucent / legacy 2D & 3D geometry drawn over Z-buffered geometry
    if !alphaVerts.isEmpty {
      enc.setRenderPipelineState(alphaPipe)
      enc.setDepthStencilState(depthStateOff)
      enc.setFragmentBytes(&noLight, length: MemoryLayout<AgLightUniform>.stride, index: 1)
      let len = alphaVerts.count * MemoryLayout<AgVertex>.stride
      if let vb = device.makeBuffer(bytes: alphaVerts, length: len, options: .storageModeShared) {
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: alphaVerts.count)
      }
    }
    if !addVerts.isEmpty {
      enc.setRenderPipelineState(addPipe)
      enc.setDepthStencilState(depthStateOff)
      enc.setFragmentBytes(&noLight, length: MemoryLayout<AgLightUniform>.stride, index: 1)
      let len = addVerts.count * MemoryLayout<AgVertex>.stride
      if let vb = device.makeBuffer(bytes: addVerts, length: len, options: .storageModeShared) {
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: addVerts.count)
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
