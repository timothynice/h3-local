import AppKit
let root = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
  for scale in [1,2] {
    let n = size * scale
    let image = NSImage(size: NSSize(width:n,height:n))
    image.lockFocus()
    let rect = NSRect(x:0,y:0,width:n,height:n)
    NSColor(calibratedRed:0.07,green:0.086,blue:0.11,alpha:1).setFill()
    NSBezierPath(roundedRect:rect.insetBy(dx:Double(n)*0.04,dy:Double(n)*0.04), xRadius:Double(n)*0.22,yRadius:Double(n)*0.22).fill()
    let inner = NSRect(x:Double(n)*0.18,y:Double(n)*0.25,width:Double(n)*0.64,height:Double(n)*0.50)
    NSColor(calibratedRed:1.0,green:0.982,blue:0.46,alpha:1).setStroke()
    let frame = NSBezierPath(roundedRect:inner,xRadius:Double(n)*0.08,yRadius:Double(n)*0.08); frame.lineWidth=Double(n)*0.025;frame.stroke()
    let text = "H3" as NSString
    let attrs: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:Double(n)*0.30,weight:.medium),.foregroundColor:NSColor(calibratedRed:1.0,green:0.982,blue:0.46,alpha:1)]
    let ts = text.size(withAttributes:attrs); text.draw(at:NSPoint(x:(Double(n)-ts.width)/2,y:(Double(n)-ts.height)/2),withAttributes:attrs)
    image.unlockFocus()
    let bitmap=NSBitmapImageRep(data:image.tiffRepresentation!)!
    let suffix = scale == 2 ? "@2x" : ""
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(root)/icon_\(size)x\(size)\(suffix).png"))
  }
}
