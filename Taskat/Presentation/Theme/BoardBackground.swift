//
//  BoardBackground.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// メイン画面（カンバン）の背景。白を基調に、淡い赤と青がにじむグラデーション。
/// 右下には、アプリのアイコンと同じ水彩画のマスカットの房を、透かしのように淡く重ねる。
///
/// 格子状に並べた点に色を割り当て、そのあいだをなめらかにつなぐ `MeshGradient` で描く。
/// 画像を使わないため、ウィンドウの大きさを変えても崩れない。
/// ダークモードでは、暗い紺を基調にして赤と青を落ち着いた色でにじませる。
struct BoardBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            gradient
            cluster
        }
        .ignoresSafeArea()
    }

    /// 房の絵。ウィンドウの短い辺の 7 割の大きさで、右下の隅に少しはみ出させて置く。
    private var cluster: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * 0.7
            Image("MuscatCluster")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: side, height: side)
                .opacity(colorScheme == .dark ? 0.14 : 0.22)
                .position(x: proxy.size.width - side * 0.38, y: proxy.size.height - side * 0.36)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var gradient: some View {
        MeshGradient(
            width: 3,
            height: 3,
            points: [
                [0.0, 0.0], [0.55, 0.0], [1.0, 0.0],
                [0.0, 0.45], [0.6, 0.5], [1.0, 0.55],
                [0.0, 1.0], [0.45, 1.0], [1.0, 1.0],
            ],
            colors: colorScheme == .dark ? Self.darkColors : Self.lightColors
        )
    }

    /// ライトモードの色。左上に淡い赤、右下に淡い青を置き、中央は白にする。
    private static let lightColors: [Color] = [
        .paleRed, .softWhite, .paleBlue.mix(with: .white, by: 0.5),
        .paleRed.mix(with: .white, by: 0.6), .white, .softWhite,
        .softWhite, .paleBlue.mix(with: .white, by: 0.4), .paleBlue,
    ]

    /// ダークモードの色。暗い紺を基調にする。
    private static let darkColors: [Color] = [
        .deepRed, .deepBase, .deepBlue.mix(with: .deepBase, by: 0.5),
        .deepRed.mix(with: .deepBase, by: 0.6), .deepBase, .deepBase,
        .deepBase, .deepBlue.mix(with: .deepBase, by: 0.4), .deepBlue,
    ]
}

// MARK: - 背景の色

private extension Color {
    /// 淡い赤（やわらかいローズを白に近づけた色）。
    static let paleRed = Color(red: 0.99, green: 0.89, blue: 0.91)

    /// 淡い青（明るい空色を白に近づけた色）。
    static let paleBlue = Color(red: 0.87, green: 0.92, blue: 0.99)

    /// わずかに温かみのある白。
    static let softWhite = Color(red: 1.0, green: 0.99, blue: 0.99)

    /// ダークモードの基調色（暗い紺）。
    static let deepBase = Color(red: 0.08, green: 0.09, blue: 0.12)

    /// ダークモードの赤。
    static let deepRed = Color(red: 0.24, green: 0.12, blue: 0.16)

    /// ダークモードの青。
    static let deepBlue = Color(red: 0.11, green: 0.16, blue: 0.27)
}

#Preview("Light") {
    BoardBackground()
        .frame(width: 900, height: 560)
}

#Preview("Dark") {
    BoardBackground()
        .frame(width: 900, height: 560)
        .preferredColorScheme(.dark)
}
