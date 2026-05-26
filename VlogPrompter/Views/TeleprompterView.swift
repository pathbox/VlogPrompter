//
//  TeleprompterView.swift
//  VlogPrompter
//
//  全屏滚动提词器：可调速度、字号、镜像、暗/亮模式、暂停/重置
//

import SwiftUI
import UIKit

struct TeleprompterView: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    @State private var speed: Double = 40        // 像素/秒
    @State private var fontSize: CGFloat = 28
    @State private var mirrored: Bool = false
    @State private var isDark: Bool = true
    @State private var isPlaying: Bool = false
    @State private var offset: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @State private var lastTick: Date = .now
    @State private var showControls: Bool = true
    @State private var hideTimer: Timer?
    @State private var isLandscape: Bool = false

    private let timer = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            (isDark ? Color.black : Color.white).ignoresSafeArea()

            GeometryReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    Text(text)
                        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                        .foregroundColor(isDark ? .white : .black)
                        .multilineTextAlignment(.center)
                        .lineSpacing(fontSize * 0.35)
                        .padding(.horizontal, 22)
                        .padding(.top, max(proxy.size.height * 0.45, 60))
                        .padding(.bottom, max(proxy.size.height * 0.7, 200))
                        .background(GeometryReader { g in
                            Color.clear.preference(key: ContentHeightKey.self, value: g.size.height)
                        })
                        .offset(y: -offset)
                        .scaleEffect(x: mirrored ? -1 : 1, y: 1, anchor: .center)
                }
                .scrollDisabled(true)
                .onAppear { viewportHeight = proxy.size.height }
                .onChange(of: proxy.size.height) { _, h in viewportHeight = h }
            }
            .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }

            // 中央阅读基准线
            VStack {
                Spacer()
                Rectangle()
                    .fill(Color.red.opacity(0.7))
                    .frame(height: 2)
                    .padding(.horizontal, 60)
                Spacer().frame(height: UIScreen.main.bounds.height * 0.55)
            }
            .allowsHitTesting(false)

            if showControls {
                VStack {
                    topBar
                    Spacer()
                    bottomBar
                }
                .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation { showControls.toggle() }
            scheduleHideControls()
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    if !isPlaying {
                        let delta = -value.translation.height / 5
                        offset = max(0, min(maxOffset, offset + delta))
                    }
                }
        )
        .onReceive(timer) { now in
            guard isPlaying else { lastTick = now; return }
            let dt = now.timeIntervalSince(lastTick)
            lastTick = now
            offset = min(maxOffset, offset + CGFloat(dt) * CGFloat(speed))
            if offset >= maxOffset { isPlaying = false }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            scheduleHideControls()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            hideTimer?.invalidate()
        }
        .statusBarHidden(true)
        .preferredColorScheme(isDark ? .dark : .light)
    }

    private var maxOffset: CGFloat {
        max(0, contentHeight - viewportHeight * 0.4)
    }

    private var topBar: some View {
        HStack {
            Button {
                // 离开前恢复竖屏
                if isLandscape { rotate(to: .portrait) }
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white, .black.opacity(0.4))
            }
            Spacer()
            HStack(spacing: 14) {
                controlButton(systemImage: isLandscape ? "rectangle.portrait.rotate" : "rectangle.landscape.rotate") {
                    isLandscape.toggle()
                    rotate(to: isLandscape ? .landscapeRight : .portrait)
                }
                controlButton(systemImage: isDark ? "sun.max.fill" : "moon.fill") {
                    isDark.toggle()
                }
                controlButton(systemImage: mirrored ? "arrow.left.arrow.right.circle.fill" : "arrow.left.arrow.right") {
                    mirrored.toggle()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                Image(systemName: "tortoise.fill").foregroundStyle(.secondary)
                Slider(value: $speed, in: 10...160)
                Image(systemName: "hare.fill").foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                Image(systemName: "textformat.size.smaller").foregroundStyle(.secondary)
                Slider(value: $fontSize, in: 16...64)
                Image(systemName: "textformat.size.larger").foregroundStyle(.secondary)
            }
            HStack(spacing: 24) {
                Button {
                    offset = 0
                    isPlaying = false
                } label: {
                    Image(systemName: "gobackward")
                        .font(.title2)
                }
                Button {
                    isPlaying.toggle()
                    lastTick = .now
                } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 56))
                }
                Button {
                    offset = maxOffset
                    isPlaying = false
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.title2)
                }
            }
            .foregroundStyle(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 14)
        .padding(.bottom, 18)
        .preferredColorScheme(.dark)
    }

    private func controlButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.white)
                .padding(10)
                .background(Color.black.opacity(0.4), in: Circle())
        }
    }

    private func scheduleHideControls() {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { _ in
            withAnimation { showControls = false }
        }
    }

    /// 在 iOS 16+ 用 requestGeometryUpdate 强制旋转屏幕
    private func rotate(to orientation: UIInterfaceOrientation) {
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else { return }
        let mask: UIInterfaceOrientationMask
        switch orientation {
        case .landscapeLeft:  mask = .landscapeLeft
        case .landscapeRight: mask = .landscapeRight
        case .portrait:       mask = .portrait
        case .portraitUpsideDown: mask = .portraitUpsideDown
        default:              mask = .portrait
        }
        if #available(iOS 16.0, *) {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
