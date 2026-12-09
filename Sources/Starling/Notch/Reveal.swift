import SwiftUI

struct Reveal: ViewModifier {
    var delay: Double

    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown ? 0 : 6)
            .offset(y: shown ? 0 : -6)
            .onAppear {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay)) { shown = true }
            }
    }
}

struct Bloom: ViewModifier {
    @State private var open = false

    func body(content: Content) -> some View {
        content
            .mask {
                GeometryReader { geo in
                    Circle()
                        .frame(width: geo.size.width * 1.6, height: geo.size.width * 1.6)
                        .scaleEffect(open ? 1 : 0.01, anchor: .center)
                        .position(x: geo.size.width / 2, y: 0)
                }
            }
            .onAppear { withAnimation(.easeOut(duration: 0.7)) { open = true } }
    }
}

extension View {
    func reveal(after delay: Double = 0) -> some View { modifier(Reveal(delay: delay)) }
    func bloom() -> some View { modifier(Bloom()) }
}
