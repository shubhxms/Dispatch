import AppKit

enum Mark {
    // Normalized coordinates with the origin at bottom left.
    static func draw(color: Bool) {
        let glyph = NSBezierPath()
        glyph.move(to:.init(x:24,y:85))
        glyph.line(to:.init(x:61,y:85))
        glyph.curve(to:.init(x:94,y:50),controlPoint1:.init(x:84,y:85),controlPoint2:.init(x:98,y:71))
        glyph.curve(to:.init(x:48,y:15),controlPoint1:.init(x:90,y:29),controlPoint2:.init(x:73,y:15))
        for (x,y) in [(11,15),(16,40),(43,40),(41,27),(76,50),(49,73),(47,60),(19,60)] {
            glyph.line(to:.init(x:x,y:y))
        }
        glyph.close()
        if color {
            NSGradient(colors:[NSColor(srgbRed:1,green:0.29,blue:0.08,alpha:1),
                               NSColor(srgbRed:1,green:0.72,blue:0.17,alpha:1)])!.draw(in:glyph,angle:75)
        } else {
            NSColor.black.setFill()
            glyph.fill()
        }
        let dash = NSBezierPath()
        dash.move(to:.init(x:6,y:55))
        dash.line(to:.init(x:37,y:55))
        dash.line(to:.init(x:35,y:45))
        dash.line(to:.init(x:4,y:45))
        dash.close()
        (color ? NSColor.white : NSColor.black).setFill()
        dash.fill()
    }
    static var template:NSImage {
        let image = NSImage(size:.init(width:20,height:20),flipped:false) { rect in
            NSGraphicsContext.current!.cgContext.scaleBy(x:rect.width/100,y:rect.height/100)
            draw(color:false)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Dispatch for Telegram"
        return image
    }
}
