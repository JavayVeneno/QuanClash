import AppKit
import SwiftUI

enum ProxyShareTab: String, CaseIterable, Identifiable {
    case link
    case yaml

    var id: String { rawValue }

    var title: String {
        switch self {
        case .link: return "分享链接"
        case .yaml: return "Clash YAML"
        }
    }
}

struct ProxyShareSheet: View {
    let entry: ProxyConfigEntry
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: ProxyShareTab
    @State private var copiedFlag: Bool = false

    private var p: ThemePalette { state.palette }
    private var shareURI: String? { entry.shareURI }
    private var yamlText: String { entry.formattedYAML }

    init(entry: ProxyConfigEntry, state: AppState) {
        self.entry = entry
        self.state = state
        let hasURI = entry.shareURI != nil
        _selectedTab = State(initialValue: hasURI ? .link : .yaml)
    }

    private var activePayload: String {
        switch selectedTab {
        case .link:
            return shareURI ?? yamlText
        case .yaml:
            return yamlText
        }
    }

    private var qrImage: NSImage? {
        ProxyQRCodeRenderer.renderNSImage(text: activePayload, dimension: 224)
    }

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack(spacing: 12) {
                TintedIconBadge(color: p.accent, systemName: "qrcode", isDark: p.isDark, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.name)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(p.ink1)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(entry.type.uppercased())
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(p.accent.opacity(p.isDark ? 0.22 : 0.12)))
                        if let ep = entry.serverEndpoint {
                            Text(ep)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(p.ink3)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(p.ink3)
                }
                .buttonStyle(.plain)
            }

            // Mode Switcher
            if shareURI != nil {
                FluidSegmentedControl(
                    items: ProxyShareTab.allCases,
                    selection: selectedTab,
                    palette: p,
                    style: .capsule,
                    isEqualWidth: true,
                    title: \.title
                ) { tab in
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                        selectedTab = tab
                        copiedFlag = false
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(p.orange)
                    Text("该协议暂不支持标准分享链接，已切换为 Clash YAML 配置")
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink2)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(p.orange.opacity(p.isDark ? 0.16 : 0.10))
                )
            }

            // QR Code Frame
            VStack(spacing: 8) {
                if let img = qrImage {
                    Image(nsImage: img)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 212, height: 212)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white)
                                .shadow(color: Color.black.opacity(p.isDark ? 0.35 : 0.08), radius: 12, y: 4)
                        )
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 36))
                            .foregroundStyle(p.ink3)
                        Text("节点配置内容过长，无法生成二维码\n请直接复制下方文本")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(width: 236, height: 180)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(p.wellBackground)
                    )
                }
            }

            // Selectable Payload Preview
            ScrollView {
                Text(activePayload)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(p.ink1)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
            }
            .frame(maxHeight: 110)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(p.wellBackground)
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
            )

            // Action Buttons
            HStack(spacing: 10) {
                if let img = qrImage {
                    Button {
                        copyQRImageToPasteboard(img)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: 12, weight: .medium))
                            Text("复制二维码")
                                .font(.system(size: 12.5, weight: .medium))
                        }
                        .foregroundStyle(p.ink1)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(p.pillBackground)
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(p.wellBackground)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    copyActivePayload()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copiedFlag ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))
                        Text(copiedFlag ? "已复制" : (selectedTab == .link && shareURI != nil ? "复制链接" : "复制 YAML"))
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(copiedFlag ? p.green : p.accent)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(width: 440)
        .background(p.canvasBase)
    }

    private func copyActivePayload() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(activePayload, forType: .string)
        copiedFlag = true
        let message = (selectedTab == .link && shareURI != nil) ? "已复制节点分享链接" : "已复制节点 YAML 配置"
        state.showToast(message)
        Task {
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            await MainActor.run {
                copiedFlag = false
            }
        }
    }

    private func copyQRImageToPasteboard(_ image: NSImage) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            pb.setData(png, forType: .png)
            pb.setData(tiff, forType: .tiff)
        } else {
            pb.writeObjects([image])
        }
        state.showToast("已复制二维码图片")
    }
}
