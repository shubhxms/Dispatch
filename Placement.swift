import AppKit
enum Placement {
    static func frame(size:NSSize,visible:NSRect,anchor:NSPoint?) -> NSRect {
        let safe = visible.insetBy(dx:12,dy:12)
        let x = (anchor?.x ?? safe.midX) - size.width / 2
        let y = anchor.map { $0.y - 6 - size.height } ?? (safe.midY - size.height / 2)
        return NSRect(x:max(safe.minX,min(x,safe.maxX-size.width)).rounded(),
                      y:max(safe.minY,min(y,safe.maxY-size.height)).rounded(),
                      width:size.width,height:size.height)
    }
}
