// flatten <png>...: draws each PNG over white and saves it without an alpha channel (App Store Connect wants
// opaque screenshots; a window capture has transparent rounded corners).

import AppKit
for path in CommandLine.arguments.dropFirst() {
  let img = NSImage(contentsOfFile: path)!; let rep = img.representations[0]
  let w = rep.pixelsWide, h = rep.pixelsHigh
  let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  ctx.setFillColor(.white); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
  var r = CGRect(x: 0, y: 0, width: w, height: h)
  ctx.draw(img.cgImage(forProposedRect: &r, context: nil, hints: nil)!, in: r)
  let out = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
  try! out.write(to: URL(fileURLWithPath: path))
}
