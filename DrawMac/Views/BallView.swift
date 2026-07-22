import SwiftUI

private struct FontScaleKey: EnvironmentKey {
    static let defaultValue: Double = 1.0
}

extension EnvironmentValues {
    var fontScale: Double {
        get { self[FontScaleKey.self] }
        set { self[FontScaleKey.self] = newValue }
    }
}

extension View {
    func scaledFont(_ baseSize: CGFloat, weight: Font.Weight = .regular) -> some View {
        self.modifier(ScaledFontModifier(baseSize: baseSize, weight: weight))
    }
}

struct ScaledFontModifier: ViewModifier {
    @AppStorage("fontScale") private var fontScale: Double = 1.0
    let baseSize: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.system(size: baseSize * CGFloat(fontScale), weight: weight))
    }
}

struct BallView: View {
    let number: Int
    var size: CGFloat = 36
    var color: Color = .blue
    @AppStorage("ballScale") private var ballScale: Double = 1.0

    var body: some View {
        let scaled = size * CGFloat(ballScale)
        ZStack {
            Circle()
                .fill(color.gradient)
                .frame(width: scaled, height: scaled)
                .shadow(color: color.opacity(0.4), radius: 3, y: 2)
            Text("\(number)")
                .font(.system(size: scaled * 0.45, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
    }
}

struct EuroStarView: View {
    let number: Int
    var size: CGFloat = 36
    @AppStorage("ballScale") private var ballScale: Double = 1.0

    var body: some View {
        let scaled = size * CGFloat(ballScale)
        ZStack {
            Circle()
                .fill(Color.yellow.gradient)
                .frame(width: scaled, height: scaled)
                .shadow(color: .yellow.opacity(0.4), radius: 3, y: 2)
            Image(systemName: "star.fill")
                .font(.system(size: scaled * 0.35))
                .foregroundColor(.orange)
            Text("\(number)")
                .font(.system(size: scaled * 0.45, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .offset(y: scaled * 0.2)
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .fontWeight(.medium)
            Spacer()
        }
    }
}

extension Color {
    static let lottoRed = Color(red: 0.9, green: 0.2, blue: 0.2)
    static let euroBlue = Color(red: 0.1, green: 0.4, blue: 0.8)
    static let teal = Color(red: 0.0, green: 0.59, blue: 0.53)
}

enum GameType: String, CaseIterable, Identifiable {
    case lotto = "Lotto"
    case euro = "EuroMillions"
    case saved = "Saved"
    case learned = "Learned"
    var id: Self { self }
}
