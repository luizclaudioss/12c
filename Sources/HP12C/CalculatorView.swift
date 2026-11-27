import SwiftUI
import HP12CCore

private struct LayoutMetrics {
    let scale: CGFloat
    let cellW: CGFloat
    let colGap: CGFloat
    let keyH: CGFloat
    let goldH: CGFloat
    let rowGap: CGFloat
    let bevelH: CGFloat
    let bezelH: CGFloat
    let lcdBezelW: CGFloat
    let lcdBezelH: CGFloat

    init(scale s: CGFloat) {
        self.scale = s
        self.cellW = floor(76 * s)
        self.colGap = max(4, round(10 * s))
        self.keyH = round(66 * s)
        self.goldH = round(20 * s)
        self.rowGap = max(4, round(8 * s))
        self.bevelH = round(24 * s)
        self.bezelH = round(154 * s)
        self.lcdBezelW = round(510 * s)
        self.lcdBezelH = round(116 * s)
    }
}

struct CalculatorView: View {
    @ObservedObject var viewModel: CalculatorViewModel

    private let row1: [Key] = [.n, .i, .pv, .pmt, .fv, .chs, .d7, .d8, .d9, .div]
    private let row2: [Key] = [.yx, .recip, .pctT, .dPct, .pct, .eex, .d4, .d5, .d6, .mul]
    private let row3Left: [Key] = [.rs, .sst, .rdown, .swap, .clx]
    private let row3Right: [Key] = [.d1, .d2, .d3, .sub]
    private let row4Left: [Key] = [.on, .f, .g, .sto, .rcl]
    private let row4Right: [Key] = [.d0, .dot, .sigmaPlus, .add]

    private let goldColor = Color(hex: 0xFFAA1D)
    private let blueColor = Color(hex: 0x38D4FF)

    private let baseWidth: CGFloat = 900
    private let baseHeight: CGFloat = 600

    private static let badgeLogo: NSImage? = {
        if let url = Bundle.main.url(forResource: "hp12c_logo", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        let devURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/hp12c_logo.png")
        return NSImage(contentsOf: devURL)
    }()

    var body: some View {
        GeometryReader { geo in
            let s = max(0.3, min(geo.size.width / baseWidth, geo.size.height / baseHeight))
            let m = LayoutMetrics(scale: s)
            calculatorBody(metrics: m, windowSize: geo.size)
        }
        .ignoresSafeArea(.all, edges: .top)
        .frame(minWidth: 600, idealWidth: baseWidth, maxWidth: .infinity, minHeight: 400, idealHeight: baseHeight, maxHeight: .infinity)
        .background(Color(hex: 0x161616))
        .onAppear {
            viewModel.installKeyboardMonitor()
        }
        .onDisappear {
            viewModel.removeKeyboardMonitor()
        }
        .sheet(isPresented: $viewModel.showingShortcuts) {
            ShortcutsSheet()
        }
    }

    private func calculatorBody(metrics m: LayoutMetrics, windowSize: CGSize) -> some View {
        let s = m.scale
        return VStack(spacing: 0) {
            topAluminumBezel(metrics: m)
                .frame(height: m.bezelH)

            goldPinLine(scale: s)

            VStack {
                keypadArea(metrics: m)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, round(13 * s))
            .padding(.top, round(10 * s))
            .padding(.bottom, round(14 * s))
            .background(
                LinearGradient(
                    colors: [Color(hex: 0x222222), Color(hex: 0x161616)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .frame(width: windowSize.width, height: windowSize.height)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x2E2E2E), Color(hex: 0x151515)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - Top Brushed Aluminum Bezel

    private func topAluminumBezel(metrics m: LayoutMetrics) -> some View {
        let s = m.scale
        return ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0xCFCCC0),
                    Color(hex: 0xB8B4A7),
                    Color(hex: 0xC6C2B6),
                    Color(hex: 0xA7A396)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            WindowDragView()

            HStack(spacing: round(28 * s)) {
                // Black LCD bezel on the left ~56%
                ZStack {
                    RoundedRectangle(cornerRadius: round(6 * s))
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x1A1A1A), Color(hex: 0x0C0C0C)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: round(6 * s))
                                .stroke(Color.black.opacity(0.7), lineWidth: 1)
                        )

                    LCDView(
                        displayText: viewModel.displayText,
                        annunciators: viewModel.annunciators,
                        blinking: viewModel.blinking,
                        isOn: viewModel.isOn,
                        scale: s
                    )
                    .padding(round(8 * s))
                }
                .frame(width: m.lcdBezelW, height: m.lcdBezelH)

                // HP 12C Logo on the right (reduced another 10% -> 0.765 of LCD height)
                let logoSize = round(m.lcdBezelH * 0.765)
                Group {
                    if let logo = Self.badgeLogo {
                        Image(nsImage: logo)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(width: logoSize, height: logoSize)
                            .clipShape(RoundedRectangle(cornerRadius: round(6 * s)))
                            .overlay(
                                RoundedRectangle(cornerRadius: round(6 * s))
                                    .stroke(Color.black.opacity(0.65), lineWidth: 1)
                            )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, round(25 * s))
        }
    }

    private func goldPinLine(scale s: CGFloat) -> some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [goldColor.opacity(0.75), goldColor, goldColor.opacity(0.75)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: max(1, round(2 * s)))
    }

    // MARK: - Keypad

    private func keypadArea(metrics m: LayoutMetrics) -> some View {
        let s = m.scale
        return VStack(spacing: m.rowGap) {
            // Row 1
            HStack(spacing: m.colGap) {
                ForEach(row1, id: \.rawValue) { key in
                    keyCell(key, metrics: m)
                }
            }

            // Row 2
            HStack(spacing: m.colGap) {
                ForEach(row2, id: \.rawValue) { key in
                    keyCell(key, metrics: m)
                }
            }

            // CLEAR bracket above SST..CLx + Rows 3 & 4 with tall ENTER
            ZStack(alignment: .topLeading) {
                HStack(alignment: .top, spacing: m.colGap) {
                    // Left 5 columns (rows 3 and 4)
                    VStack(spacing: m.rowGap) {
                        HStack(spacing: m.colGap) {
                            ForEach(row3Left, id: \.rawValue) { key in
                                keyCell(key, metrics: m)
                            }
                        }
                        HStack(spacing: m.colGap) {
                            ForEach(row4Left, id: \.rawValue) { key in
                                keyCell(key, metrics: m)
                            }
                        }
                    }

                    // Column 6: Tall ENTER key spanning rows 3 and 4
                    enterKeyCell(metrics: m)

                    // Right 4 columns (rows 3 and 4)
                    VStack(spacing: m.rowGap) {
                        HStack(spacing: m.colGap) {
                            ForEach(row3Right, id: \.rawValue) { key in
                                keyCell(key, metrics: m)
                            }
                        }
                        HStack(spacing: m.colGap) {
                            ForEach(row4Right, id: \.rawValue) { key in
                                keyCell(key, metrics: m)
                            }
                        }
                    }
                }
                .padding(.top, round(14 * s))

                // Gold CLEAR bracket spanning cols 1..4 (SST, R↓, x≷y, CLx)
                clearBracket(metrics: m)
                    .offset(x: m.cellW + m.colGap, y: round(-2 * s))
            }
        }
        .padding(round(12 * s))
        .background(
            RoundedRectangle(cornerRadius: round(6 * s))
                .stroke(goldColor.opacity(0.65), lineWidth: 1)
        )
    }

    private func clearBracket(metrics m: LayoutMetrics) -> some View {
        let s = m.scale
        let spanWidth = m.cellW * 4 + m.colGap * 3
        let clearGap = round(34 * s)
        let yLine = round(9 * s)
        let bracketH = round(18 * s)
        return ZStack {
            Path { path in
                let xInset = round(4 * s)
                let yBottom = round(15 * s)
                path.move(to: CGPoint(x: xInset, y: yBottom))
                path.addLine(to: CGPoint(x: xInset, y: yLine))
                path.addLine(to: CGPoint(x: round(spanWidth * 0.5) - clearGap, y: yLine))
                path.move(to: CGPoint(x: round(spanWidth * 0.5) + clearGap, y: yLine))
                path.addLine(to: CGPoint(x: spanWidth - xInset, y: yLine))
                path.addLine(to: CGPoint(x: spanWidth - xInset, y: yBottom))
            }
            .stroke(goldColor, lineWidth: max(1, round(1.5 * s)))

            Text("CLEAR")
                .font(.system(size: round(12.5 * s), weight: .semibold))
                .tracking(0.8 * s)
                .foregroundColor(goldColor)
                .offset(y: round(-1 * s))
        }
        .frame(width: spanWidth, height: bracketH)
    }

    private func keyCell(_ key: Key, metrics m: LayoutMetrics) -> some View {
        let s = m.scale
        let vSpace = max(1, round(2 * s))
        return VStack(spacing: vSpace) {
            Text(key.labels.gold ?? "")
                .font(.system(size: round(14.5 * s), weight: .semibold))
                .foregroundColor(goldColor)
                .frame(height: m.goldH)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            HPKeyButton(
                key: key,
                isPressed: viewModel.pressedKey == key || viewModel.mousePressedKey == key,
                goldColor: goldColor,
                blueColor: blueColor,
                width: m.cellW,
                height: m.keyH,
                bevelHeight: m.bevelH,
                scale: s,
                onPressChanged: { down in
                    viewModel.mousePressedKey = down ? key : nil
                },
                action: {
                    viewModel.press(key)
                }
            )
            .frame(width: m.cellW, height: m.keyH)
        }
        .frame(width: m.cellW)
    }

    private func enterKeyCell(metrics m: LayoutMetrics) -> some View {
        let s = m.scale
        let vSpace = max(1, round(2 * s))
        let tallHeight = m.keyH * 2 + m.goldH + m.rowGap + vSpace
        return VStack(spacing: vSpace) {
            Text(Key.enter.labels.gold ?? "")
                .font(.system(size: round(14.5 * s), weight: .semibold))
                .foregroundColor(goldColor)
                .frame(height: m.goldH)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            HPKeyButton(
                key: .enter,
                isPressed: viewModel.pressedKey == .enter || viewModel.mousePressedKey == .enter,
                goldColor: goldColor,
                blueColor: blueColor,
                width: m.cellW,
                height: tallHeight,
                bevelHeight: m.bevelH,
                scale: s,
                isEnter: true,
                onPressChanged: { down in
                    viewModel.mousePressedKey = down ? .enter : nil
                },
                action: {
                    viewModel.press(.enter)
                }
            )
            .frame(width: m.cellW, height: tallHeight)
        }
        .frame(width: m.cellW)
    }
}

private struct HPKeyButton: View {
    let key: Key
    let isPressed: Bool
    let goldColor: Color
    let blueColor: Color
    let width: CGFloat
    let height: CGFloat
    let bevelHeight: CGFloat
    let scale: CGFloat
    var isEnter: Bool = false
    let onPressChanged: (Bool) -> Void
    let action: () -> Void

    private var isGoldKey: Bool { key == .f }
    private var isBlueKey: Bool { key == .g }

    private static let symbolBlueLabels: Set<String> = [
        "12×", "12÷", "√x", "eˣ", "x²", "x≤y", "x=0", "x̂,r", "ŷ,r", "n!", "x̄", "x̄w", "s", "Σ−"
    ]

    var body: some View {
        let s = scale
        let cornerR = round(5 * s)
        let innerR = max(2, cornerR - 1)
        ZStack(alignment: .bottom) {
            // Keycap body
            RoundedRectangle(cornerRadius: cornerR)
                .fill(keyGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerR)
                        .stroke(Color.black.opacity(0.85), lineWidth: 1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: innerR)
                        .stroke(Color.white.opacity(isGoldKey || isBlueKey ? 0.25 : 0.10), lineWidth: 1)
                        .padding(1)
                )
                .shadow(color: .black.opacity(0.55), radius: isPressed ? 1 : max(1, round(2 * s)), x: 0, y: isPressed ? 0 : max(1, round(1.5 * s)))

            VStack(spacing: 0) {
                // Primary white/black top face
                ZStack {
                    if isEnter {
                        VStack(spacing: max(1, round(2 * s))) {
                            ForEach(["E", "N", "T", "E", "R"], id: \.self) { letter in
                                Text(letter)
                                    .font(.system(size: round(14.5 * s), weight: .medium))
                                    .foregroundColor(.white)
                            }
                        }
                    } else {
                        Text(key.labels.primary)
                            .font(.system(size: round(primaryFontSize * s), weight: primaryFontWeight))
                            .foregroundColor((isGoldKey || isBlueKey) ? Color(hex: 0x151515) : .white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, round(4 * s))

                // Lower front blue-label bevel strip (regular weight, sharp)
                if let blueLabel = key.labels.blue {
                    let isSymbol = Self.symbolBlueLabels.contains(blueLabel)
                    let blueFontSize = round((isSymbol ? 16.5 : 15.0) * s)
                    ZStack {
                        Rectangle()
                            .fill(Color.black.opacity(0.62))
                        Text(blueLabel)
                            .font(.system(size: blueFontSize, weight: .regular))
                            .foregroundColor(blueColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                            .padding(.horizontal, round(2 * s))
                    }
                    .frame(height: bevelHeight)
                } else {
                    Spacer().frame(height: max(2, round(4 * s)))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerR))

            if isPressed {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(Color.black.opacity(0.22))
            }
        }
        .offset(y: isPressed ? 1 : 0)
        .animation(.easeOut(duration: 0.05), value: isPressed)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        onPressChanged(true)
                    }
                }
                .onEnded { value in
                    onPressChanged(false)
                    let pad = round(8 * s)
                    if value.location.x >= -pad && value.location.x <= width + pad &&
                       value.location.y >= -pad && value.location.y <= height + pad {
                        action()
                    }
                }
        )
    }

    private var primaryFontSize: CGFloat {
        if key.digitValue != nil || key == .dot {
            return 23
        }
        if key == .add || key == .sub || key == .mul || key == .div {
            return 25
        }
        if isGoldKey || isBlueKey {
            return 22
        }
        return 17
    }

    private var primaryFontWeight: Font.Weight {
        (isGoldKey || isBlueKey) ? .semibold : .medium
    }

    private var keyGradient: LinearGradient {
        if isGoldKey {
            return LinearGradient(
                colors: [Color(hex: 0xFFB324), Color(hex: 0xE08400)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        if isBlueKey {
            return LinearGradient(
                colors: [Color(hex: 0x38C0FF), Color(hex: 0x167FD1)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [Color(hex: 0x414141), Color(hex: 0x262626)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

private struct WindowDragView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DragNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragNSView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
