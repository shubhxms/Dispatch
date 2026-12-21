import SwiftUI

struct TearLine:View {
    var body:some View {
        GeometryReader { geo in
            Path { p in
                p.move(to:.zero)
                p.addLine(to:.init(x:geo.size.width,y:0))
            }.stroke(Color.secondary.opacity(0.38),style:StrokeStyle(lineWidth:1,dash:[4,4]))
        }.frame(height:1)
    }
}

struct LaunchButton:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(.body,design:.rounded,weight:.bold))
            .padding(.horizontal,15).frame(height:34)
            .foregroundStyle(enabled ? Color.black : Color.secondary)
            .background(enabled ? Color(red:1,green:0.65,blue:0.15) : Color.secondary.opacity(0.13),in:Capsule())
            .shadow(color:.orange.opacity(enabled ? 0.17 : 0),radius:5,y:2)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

struct SendStyle:ViewModifier {
    let ember:Bool
    func body(content:Content) -> some View {
        if ember {
            content.buttonStyle(LaunchButton())
        } else {
            content.buttonStyle(.borderedProminent).controlSize(.large).buttonBorderShape(.capsule)
        }
    }
}
