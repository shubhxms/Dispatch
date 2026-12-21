import AppKit

@main enum WindowTests {
    @MainActor static func main() {
        for screen in [NSRect(x:-1920,y:0,width:1920,height:1055),
                       NSRect(x:0,y:28,width:1512,height:918),
                       NSRect(x:900,y:-900,width:1440,height:900)] {
            for h in [296.0,460,536] {
                let size = NSSize(width:394,height:h)
                for anchor in [nil,NSPoint(x:screen.maxX,y:screen.maxY+20),NSPoint(x:screen.minX,y:screen.maxY)] {
                    let rect = Placement.frame(size:size,visible:screen,anchor:anchor)
                    precondition(screen.contains(rect))
                    if anchor == nil {
                        precondition(abs(rect.midX-screen.midX)<1 && abs(rect.midY-screen.midY)<1)
                    }
                }
            }
        }
        print("27 placement checks passed")
    }
}
