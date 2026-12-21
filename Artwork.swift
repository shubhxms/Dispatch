import AppKit

@main enum Artwork {
    static func rgb(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor {
        NSColor(srgbRed:r,green:g,blue:b,alpha:1)
    }
    static func main() throws {
        var entries = Data()
        var types = ["icp4","ic11","icp5","ic12","ic07","ic13","ic08","ic14","ic09","ic10"]
        func chunk(_ type:String,_ payload:Data) -> Data {
            var length = UInt32(payload.count+8).bigEndian
            return Data(type.utf8) + withUnsafeBytes(of:&length){ Data($0) } + payload
        }
        for size in [16,32,128,256,512] {
            for factor in 1...2 {
                let n = size * factor
                let bmp = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
                NSGraphicsContext.saveGraphicsState()
                let ctx = NSGraphicsContext(bitmapImageRep:bmp)!
                NSGraphicsContext.current = ctx
                let g = ctx.cgContext
                g.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
                let tile = NSBezierPath(roundedRect:.init(x:100,y:100,width:824,height:824),xRadius:188,yRadius:188)
                g.saveGState()
                g.setShadow(offset:.init(width:0,height:-15),blur:26,color:NSColor.black.withAlphaComponent(0.33).cgColor)
                rgb(0.08,0.08,0.09).setFill()
                tile.fill()
                g.restoreGState()
                NSGradient(colors:[rgb(0.055,0.055,0.07),rgb(0.13,0.13,0.15),rgb(0.26,0.26,0.27)])!.draw(in:tile,angle:67)
                NSColor.white.withAlphaComponent(0.29).setStroke()
                tile.lineWidth = 5
                tile.stroke()
                g.translateBy(x:165,y:170)
                g.scaleBy(x:6.85,y:6.85)
                g.setShadow(offset:.init(width:0,height:-CGFloat(n)*0.012),blur:CGFloat(n)*0.018,color:rgb(0,0,0).withAlphaComponent(0.36).cgColor)
                g.beginTransparencyLayer(auxiliaryInfo:nil)
                Mark.draw(color:true)
                g.endTransparencyLayer()
                NSGraphicsContext.restoreGraphicsState()
                let png = bmp.representation(using:.png,properties:[:])!
                entries += chunk(types.removeFirst(),png)
            }
        }
        try chunk("icns",entries).write(to:URL(fileURLWithPath:"build/Dispatch.app/Contents/Resources/Dispatch.icns"))
    }
}
