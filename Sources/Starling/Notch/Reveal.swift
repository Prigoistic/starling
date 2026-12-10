import SwiftUI

struct Reveal: ViewModifier {
    var delay: Double

    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : -4)
            .onAppear {
                withAnimation(Motion.move.delay(delay)) { shown = true }
            }
    }
}

extension View {
    func reveal(after delay: Double = 0) -> some View { modifier(Reveal(delay: delay)) }
}
