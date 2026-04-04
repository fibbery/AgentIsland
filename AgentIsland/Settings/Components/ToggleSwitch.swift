import SwiftUI

struct ToggleSwitch: View {
    @Binding var isOn: Bool

    private let width: CGFloat = 40
    private let height: CGFloat = 24
    private let thumbPadding: CGFloat = 2
    private let thumbSize: CGFloat = 20

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? Color.green : Color.gray.opacity(0.4))
                .frame(width: width, height: height)

            Circle()
                .fill(Color.white)
                .shadow(color: .black.opacity(0.15), radius: 1, x: 0, y: 1)
                .frame(width: thumbSize, height: thumbSize)
                .padding(.horizontal, thumbPadding)
        }
        .animation(.easeInOut(duration: 0.2), value: isOn)
        .onTapGesture {
            isOn.toggle()
        }
    }
}
