import AppKit
import SwiftUI

/// Pílula flutuante que aparece enquanto um site de distração está liberado.
@MainActor
final class HUDController {
    private weak var model: AppModel?
    private var panel: NSPanel?

    init(model: AppModel) { self.model = model }

    func update() {
        guard let model, let s = model.state else { return hide() }
        let open = s.openGrants(at: Date())
        if open.isEmpty { hide() } else { show(model) }
    }

    private func show(_ model: AppModel) {
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 96),
                            styleMask: [.nonactivatingPanel, .borderless],
                            backing: .buffered, defer: false)
            p.isFloatingPanel = true
            p.level = .floating
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = NSHostingView(rootView: HUDView().trancaLocale(model.lang).environment(model))
            if let screen = NSScreen.main {
                let f = screen.visibleFrame
                p.setFrameOrigin(NSPoint(x: f.maxX - 376, y: f.maxY - 112))
            }
            panel = p
        }
        guard let panel else { return }
        if panel.isVisible {
            // Estava sumindo e o site foi liberado de novo: volta na hora.
            if panel.alphaValue < 1 { panel.alphaValue = 1 }
            return
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 1
        }
    }

    private func hide() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 0
        }, completionHandler: { if panel.alphaValue < 0.01 { panel.orderOut(nil) } })
    }
}

struct HUDView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let grant = model.state?.openGrants(at: ctx.date).first
            HStack(spacing: 12) {
                TicoView(mood: .watch, stage: model.tico?.stage ?? 0, size: 52)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L.f("hud.title", grant?.domain ?? "")).font(.ui(13, .semibold)).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(Fmt.clock(grant?.remainingSeconds ?? 0))
                            .font(.ui(18, .bold)).monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                    }
                    Bar(value: grant.map { $0.remainingSeconds / $0.allowedSeconds } ?? 0, color: Theme.distraction, height: 5)
                    Text(model.tracker.lastHost.flatMap { h in grant.map { Domains.match(host: h, in: [$0.domain]) != nil } } == true
                         ? L.t("hud.counting") : L.t("hud.paused"))
                        .font(.ui(11)).foregroundStyle(Theme.muted)
                }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(width: 360)
            .frame(minHeight: 96)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: 0x24252C, opacity: 0.96)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.10)))
        }
    }
}
