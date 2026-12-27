import AppKit
import SwiftUI

struct ProfilesView: View {
    @Bindable var state: AppState

    @State private var focusedIndex: Int = 0
    @State private var isExpanded: Bool = true
    @State private var isAddingDraft: Bool = false
    @State private var editingProfileId: UUID? = nil
    @State private var showFullURL: Bool = false
    @State private var dragOffsetX: CGFloat = 0

    // Inline Add / Edit Form Fields
    @State private var formName: String = ""
    @State private var formURL: String = ""
    @State private var formAutoUpdate: Bool = true
    @State private var formIntervalHours: Int = 24
    @State private var isSavingForm: Bool = false

    // Preview Sheet & Delete Confirmation
    @State private var previewProfile: ProfileSubscription? = nil
    @State private var previewYAMLText: String = ""
    @State private var deleteCandidate: ProfileSubscription? = nil

    private var p: ThemePalette { state.palette }

    private static let stackedHueShifts: [Double] = [0.0, 0.08, -0.08, 0.16, -0.16]

    private func cardAccent(for profile: ProfileSubscription, index: Int) -> Color {
        if state.activeProfileId == profile.id || index == 0 {
            return p.accent
        }
        let shift = Self.stackedHueShifts[index % Self.stackedHueShifts.count]
        return Color(hex: DynamicBrandIconRenderer.shiftedAccentHex(from: p.accentHex, hueShift: shift, saturationScale: 0.92, brightnessScale: 0.98))
    }

    private var safeIndex: Int {
        guard !state.profiles.isEmpty else { return 0 }
        return min(max(focusedIndex, 0), state.profiles.count - 1)
    }

    var body: some View {
        VStack(spacing: 12) {
            topActionHeader

            if let err = state.profileErrorMessage {
                errorBanner(err)
            }

            if state.profiles.isEmpty && !isAddingDraft {
                emptyProfilesState
            } else {
                carouselStage
                if !isAddingDraft {
                    pagerBar
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            syncFocusToActiveProfile()
        }
        .onChange(of: state.activeProfileId) { _, _ in
            syncFocusToActiveProfile()
        }
        .sheet(item: $previewProfile) { profile in
            yamlPreviewSheet(for: profile)
        }
        .alert(
            "确认删除配置？",
            isPresented: Binding(
                get: { deleteCandidate != nil },
                set: { if !$0 { deleteCandidate = nil } }
            ),
            presenting: deleteCandidate
        ) { target in
            Button("取消", role: .cancel) { deleteCandidate = nil }
            Button("删除", role: .destructive) {
                state.deleteProfile(target.id)
                deleteCandidate = nil
                focusedIndex = min(focusedIndex, max(0, state.profiles.count - 1))
            }
        } message: { target in
            Text("将永久删除「\(target.displayName)」及其本地 YAML 与关联链式代理配置。")
        }
    }

    // MARK: - Top Compact Action Header

    private var topActionHeader: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("订阅与本地配置")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(p.ink1)
                Text(state.profiles.isEmpty ? "添加远程订阅或导入本地 YAML 以加载代理组与节点" : "共 \(state.profiles.count) 份配置 · 点击后方卡片顶部边缘或左右滑动切换")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
            }

            Spacer()

            Button {
                startAddSubscription()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("添加订阅")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(p.accent)
                        .shadow(color: p.accent.opacity(0.32), radius: 8, y: 3)
                )
            }
            .buttonStyle(.plain)

            Button {
                if let newId = state.importLocalYAMLPanel(),
                   let idx = state.profiles.firstIndex(where: { $0.id == newId }) {
                    isAddingDraft = false
                    editingProfileId = nil
                    focusedIndex = idx
                    isExpanded = true
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 12.5, weight: .medium))
                    Text("导入本地文件")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .foregroundStyle(p.ink1)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(p.pillBackground)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                )
            }
            .buttonStyle(.plain)

            if state.profiles.contains(where: { $0.sourceType == .url }) {
                Button {
                    Task { await state.refreshAllRemoteProfiles() }
                } label: {
                    HStack(spacing: 5) {
                        if !state.updatingProfileIds.isEmpty {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text("全部刷新")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(p.ink2)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.pillBackground)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(p.red)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(p.red)
            Spacer()
            Button {
                state.profileErrorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(p.ink3)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(p.red.opacity(0.09))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.red.opacity(0.28), lineWidth: 0.7))
        )
    }

    // MARK: - 3D Stacked Subscription Carousel (Smooth Identity-Preserving Spring Animation)

    private var carouselStage: some View {
        let count = state.profiles.count
        let dragProgress = min(1.0, abs(dragOffsetX) / 140.0)

        return ZStack(alignment: .top) {
            if isAddingDraft {
                // Background existing profiles tucked cleanly behind the new draft card
                ForEach(Array(state.profiles.prefix(3).enumerated()), id: \.element.id) { idx, profile in
                    let depth = idx + 1
                    stackedBackCard(profile: profile, index: idx, depth: depth)
                        .allowsHitTesting(false)
                }

                // Foreground Add Subscription Draft Card
                draftCreateCard
                    .frame(maxWidth: 640)
                    .padding(.top, 56)
                    .zIndex(50)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            } else {
                // Keep ForEach order STABLE by profile.id and use ONE unified view type across
                // depth 0..N so SwiftUI smoothly interpolates offset, scale, rotation, opacity & zIndex!
                ForEach(Array(state.profiles.enumerated()), id: \.element.id) { idx, profile in
                    let depth = count > 0 ? (idx - safeIndex + count) % count : 0
                    let isFront = (depth == 0)
                    let isVisible = (depth <= 4)

                    let targetY: CGFloat = {
                        if isFront { return 64 }
                        if depth == 1 { return 38 + dragProgress * 10 }
                        if depth == 2 { return 18 }
                        return max(2, 18 - CGFloat(depth - 2) * 14)
                    }()
                    let targetX: CGFloat = {
                        if isFront { return dragOffsetX }
                        if depth == 1 { return 16 * (1 - dragProgress * 0.5) }
                        if depth == 2 { return -20 }
                        if depth == 3 { return 24 }
                        return -26
                    }()
                    let targetScale: CGFloat = {
                        if isFront { return 1.0 - dragProgress * 0.02 }
                        if depth == 1 { return 0.96 + dragProgress * 0.02 }
                        return max(0.84, 0.96 - CGFloat(depth - 1) * 0.04)
                    }()
                    let targetAngle: Double = {
                        if isFront { return Double(dragOffsetX / 52.0) }
                        if depth == 1 { return -1.2 * (1 - dragProgress * 0.5) }
                        if depth == 2 { return 1.5 }
                        if depth == 3 { return -2.0 }
                        return 2.3
                    }()
                    let targetOpacity: Double = {
                        if !isVisible { return 0 }
                        if isFront { return 1.0 }
                        return max(0.38, 0.92 - Double(depth - 1) * 0.16)
                    }()
                    let targetZ: Double = isFront ? 40 : (isVisible ? Double(40 - depth * 5) : 0)

                    unifiedCarouselCard(profile: profile, colorIndex: idx, isFront: isFront)
                        .frame(maxWidth: 640)
                        .scaleEffect(targetScale)
                        .rotationEffect(.degrees(targetAngle))
                        .rotation3DEffect(
                            .degrees(isFront ? Double(-dragOffsetX / 28.0) : Double(min(depth, 3)) * 1.5),
                            axis: (x: isFront ? 0 : 1, y: isFront ? 1 : 0, z: 0),
                            perspective: 0.65
                        )
                        .offset(x: targetX, y: targetY)
                        .opacity(targetOpacity)
                        .zIndex(targetZ)
                        .allowsHitTesting(isVisible)
                        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .onTapGesture {
                            guard !isFront, editingProfileId == nil else { return }
                            withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
                                focusedIndex = idx
                                isExpanded = true
                                showFullURL = false
                            }
                        }
                        .gesture(
                            isFront && editingProfileId == nil && count > 1
                                ? DragGesture(minimumDistance: 16)
                                    .onChanged { val in
                                        dragOffsetX = val.translation.width * 0.48
                                    }
                                    .onEnded { val in
                                        let projected = val.predictedEndTranslation.width
                                        withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
                                            if val.translation.width < -60 || projected < -140 {
                                                stepCarousel(1)
                                            } else if val.translation.width > 60 || projected > 140 {
                                                stepCarousel(-1)
                                            }
                                            dragOffsetX = 0
                                        }
                                    }
                                : nil
                        )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 10)
        .animation(.spring(response: 0.44, dampingFraction: 0.80), value: focusedIndex)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: isAddingDraft)
    }

    /// Unified identity-preserving card used for both foreground (`isFront == true`) and
    /// stacked background (`isFront == false`) positions so SwiftUI animates card transitions smoothly.
    private func unifiedCarouselCard(profile: ProfileSubscription, colorIndex: Int, isFront: Bool) -> some View {
        let accent = cardAccent(for: profile, index: colorIndex)
        let isActive = state.activeProfileId == profile.id
        let isEditingThis = isFront && editingProfileId == profile.id
        let isUpdating = state.updatingProfileIds.contains(profile.id)
        let info = profile.subscriptionInfo

        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: isFront ? 12 : 8) {
                HStack(spacing: 6) {
                    profileBadge(profile.sourceType.label, color: profile.sourceType == .url ? p.accent : p.blue)
                    profileBadge(isActive ? "使用中" : "未启用", color: isActive ? p.green : p.ink3, dot: isActive)
                    Spacer()
                    if isFront && !isEditingThis {
                        iconCircleButton(symbol: "pencil", help: "编辑配置") {
                            beginEdit(profile)
                        }
                        iconCircleButton(symbol: "doc.text.magnifyingglass", help: "预览 / 编辑 YAML") {
                            openPreview(profile)
                        }
                        Menu {
                            Button("预览 YAML") { openPreview(profile) }
                            if profile.sourceType == .url {
                                Button("复制订阅链接") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(profile.url, forType: .string)
                                    state.showToast("已复制订阅链接")
                                }
                            } else {
                                Button("替换本地 YAML 文件…") {
                                    state.replaceLocalYAMLPanel(for: profile.id)
                                }
                            }
                            Divider()
                            Button("删除配置", role: .destructive) {
                                deleteCandidate = profile
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(p.ink3)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(p.hoverFill))
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .frame(width: 28, height: 28)
                    } else if !isFront {
                        Text(ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.ink3)
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(profile.displayName)
                        .font(.system(size: isFront ? 20 : 17, weight: .bold))
                        .foregroundStyle(p.ink1)
                        .lineLimit(isFront ? 2 : 1)

                    if isFront {
                        HStack(spacing: 6) {
                            Text(ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))
                            Text("·")
                            Text(profile.sourceType.sourceBadge)
                            Text("·")
                            Text("\(profile.nodeCount) 个节点")
                            if profile.groupCount > 0 {
                                Text("·")
                                Text("\(profile.groupCount) 个代理组")
                            }
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink3)
                    }
                }

                if isFront {
                    coverBody(profile: profile, info: info, accent: accent)

                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            isExpanded.toggle()
                            if !isExpanded { editingProfileId = nil }
                        }
                    } label: {
                        HStack {
                            Text(isExpanded ? "收起详情" : "展开详情与操作")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(p.ink3)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(p.ink3)
                                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        }
                        .padding(.top, 9)
                        .overlay(alignment: .top) {
                            Rectangle().fill(p.hairline).frame(height: 0.6)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, isFront ? (isExpanded ? 8 : 14) : 18)

            if isFront && isExpanded {
                if isEditingThis {
                    inlineEditForm(isDraft: false, targetProfile: profile)
                } else {
                    expandedDetails(profile: profile, isActive: isActive, isUpdating: isUpdating, info: info)
                }
            }
        }
        .frame(minHeight: isFront ? nil : 220, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(p.isDark ? Color(hex: "#161822") : Color.white)
        )
        .surfaceCard(palette: p, cornerRadius: 24)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(accent)
                .frame(height: 3.5)
                .shadow(color: accent.opacity(isFront ? 0.50 : 0.40), radius: isFront ? 10 : 8, y: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: isFront ? accent.opacity(p.isDark ? 0.22 : 0.14) : .clear, radius: 28, y: 14)
    }

    private func stackedBackCard(profile: ProfileSubscription, index: Int, depth: Int) -> some View {
        let accent = cardAccent(for: profile, index: index)
        let offsetY: CGFloat = depth == 1 ? 38 : (depth == 2 ? 18 : max(2, 18 - CGFloat(depth - 2) * 14))
        let offsetX: CGFloat = depth == 1 ? 16 : (depth == 2 ? -20 : (depth == 3 ? 24 : -26))
        let scale: CGFloat = max(0.84, 0.96 - CGFloat(depth - 1) * 0.04)
        let angle: Double = depth == 1 ? -1.2 : (depth == 2 ? 1.5 : (depth == 3 ? -2.0 : 2.3))
        let opacity: Double = max(0.36, 0.92 - Double(depth - 1) * 0.16)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                profileBadge(profile.sourceType.label, color: profile.sourceType == .url ? p.accent : p.blue)
                if state.activeProfileId == profile.id {
                    profileBadge("使用中", color: p.green, dot: true)
                }
                Spacer()
                Text(ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))
                    .font(.system(size: 11.5))
                    .foregroundStyle(p.ink3)
            }
            Text(profile.displayName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(p.ink1)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .frame(maxWidth: 640)
        .frame(height: 220)
        .surfaceCard(palette: p, cornerRadius: 24)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(accent)
                .frame(height: 3.5)
                .shadow(color: accent.opacity(0.45), radius: 8, y: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .scaleEffect(scale)
        .rotationEffect(.degrees(angle))
        .offset(x: offsetX, y: offsetY)
        .opacity(opacity)
    }

    @ViewBuilder
    private func coverBody(profile: ProfileSubscription, info: ProfileSubscriptionInfo?, accent: Color) -> some View {
        if profile.sourceType == .file {
            HStack(spacing: 13) {
                TintedIconBadge(color: accent, systemName: "doc.text", isDark: p.isDark, size: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text("本地 YAML 配置")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Text("\(profile.nodeCount) 个节点 · \(profile.originalFilePath ?? profile.localFileName)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(p.ink3)
                        .lineLimit(1)
                }
                Spacer()
            }
        } else if let info, info.hasTraffic {
            HStack(spacing: 16) {
                // 82pt Circular Remaining Traffic Ring (matches Windows _RemainingRing)
                ZStack {
                    Circle()
                        .stroke(p.accent.opacity(0.12), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: CGFloat(info.remainingPercent / 100.0))
                        .stroke(p.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 1) {
                        Text(String(format: "%.1f%%", info.remainingPercent))
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Text("剩余流量")
                            .font(.system(size: 9.5))
                            .foregroundStyle(p.ink3)
                    }
                }
                .frame(width: 82, height: 82)

                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: "已用 %.1f%%", info.usedPercent))
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink3)
                    Text("\(ByteFormatter.string(bytes: info.usedBytes)) / \(ByteFormatter.string(bytes: info.totalBytes))")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.ink1)
                    if let exp = info.expireDate {
                        Text("到期 \(ByteFormatter.dateOnly(exp)) · 剩余 \(info.daysRemaining ?? 0) 天")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    } else {
                        Text("到期 长期有效")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                }
                Spacer()
            }
        } else {
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .foregroundStyle(p.ink3)
                Text("订阅未返回流量与到期头（Subscription-Userinfo）")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
                Spacer()
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(p.wellBackground)
            )
        }
    }

    private func expandedDetails(
        profile: ProfileSubscription,
        isActive: Bool,
        isUpdating: Bool,
        info: ProfileSubscriptionInfo?
    ) -> some View {
        let currentNodeLabel = isActive && !state.currentActiveNodeName.isEmpty ? state.currentActiveNodeName : "—"
        let groupLabel = isActive ? (state.primarySelectorGroup?.name ?? "—") : (profile.currentGroupName ?? "—")

        return VStack(alignment: .leading, spacing: 11) {
            // Usage Bar Strip when traffic info exists
            if let info, info.hasTraffic {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("\(ByteFormatter.string(bytes: info.usedBytes)) / \(ByteFormatter.string(bytes: info.totalBytes))")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Spacer()
                        Text(String(format: "已用 %.1f%%", info.usedPercent))
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.accent)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.accent.opacity(0.12))
                            Capsule()
                                .fill(p.accent)
                                .frame(width: max(6, g.size.width * CGFloat(info.usedPercent / 100.0)))
                        }
                    }
                    .frame(height: 6)

                    HStack(spacing: 16) {
                        metaKV("到期时间", info.expireDate.map(ByteFormatter.dateOnly) ?? "长期有效")
                        metaKV("剩余天数", info.daysRemaining.map { "\($0) 天" } ?? "不限")
                        metaKV("上次更新", ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(p.accent.opacity(p.isDark ? 0.08 : 0.05))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.accent.opacity(0.14), lineWidth: 0.7))
                )
            }

            // 4 Mini Stat Tiles (Windows _buildStats)
            HStack(spacing: 8) {
                miniStatTile(icon: "globe", color: p.accent, label: "节点数", value: "\(profile.nodeCount)")
                miniStatTile(icon: "scope", color: p.green, label: "当前节点", value: currentNodeLabel)
                miniStatTile(icon: "list.bullet", color: p.blue, label: "策略组", value: groupLabel)
                miniStatTile(icon: "clock", color: p.orange, label: "自动更新", value: profile.autoUpdateSummary)
            }

            // Source Strip (URL with eye mask toggle or Local File Path)
            HStack(spacing: 9) {
                TintedIconBadge(
                    color: p.accent,
                    systemName: profile.sourceType == .url ? "link" : "doc.text",
                    isDark: p.isDark,
                    size: 28
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.sourceType == .url ? "订阅链接" : "本地文件来源")
                        .font(.system(size: 10.5))
                        .foregroundStyle(p.ink3)
                    Text(
                        profile.sourceType == .url
                            ? (showFullURL ? profile.url : maskedURL(profile.url))
                            : (profile.originalFilePath ?? profile.localFileName)
                    )
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(p.ink2)
                    .lineLimit(1)
                }
                Spacer(minLength: 6)
                if profile.sourceType == .url {
                    iconCircleButton(symbol: showFullURL ? "eye" : "eye.slash", help: showFullURL ? "隐藏链接" : "显示完整链接") {
                        showFullURL.toggle()
                    }
                    miniOutlineButton("复制") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(profile.url, forType: .string)
                        state.showToast("已复制订阅链接")
                    }
                } else {
                    miniOutlineButton("替换文件") {
                        state.replaceLocalYAMLPanel(for: profile.id)
                    }
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(p.wellBackground)
            )

            // Primary Action Row (Enable / Refresh / Edit / Preview / Delete)
            HStack(spacing: 8) {
                if isActive {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                        Text("当前已启用")
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent.opacity(0.11)))
                } else {
                    Button {
                        state.activateProfile(profile.id)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark")
                            Text("设为当前配置")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent))
                    }
                    .buttonStyle(.plain)
                }

                if profile.sourceType == .url {
                    Button {
                        Task { await state.updateRemoteProfile(profile.id) }
                    } label: {
                        HStack(spacing: 5) {
                            if isUpdating {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(isUpdating ? "刷新中…" : "立即刷新")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.wellBackground))
                    }
                    .buttonStyle(.plain)
                    .disabled(isUpdating)
                }

                Button { beginEdit(profile) } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil")
                        Text("编辑")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7.5)
                }
                .buttonStyle(.plain)

                Button { openPreview(profile) } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                        Text("预览 YAML")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7.5)
                }
                .buttonStyle(.plain)

                Spacer()

                Button { deleteCandidate = profile } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                        Text("删除")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7.5)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 18)
    }

    // MARK: - Inline Draft Create Card & Edit Form

    private var draftCreateCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                profileBadge("新建订阅", color: p.accent)
                Text(formName.trimmingCharacters(in: .whitespaces).isEmpty ? "添加远程订阅或导入本地 YAML" : formName)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(p.ink1)
                Text("输入 Clash / Mihomo 订阅链接，将自动拉取节点并解析流量到期信息。")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 12)

            Rectangle().fill(p.hairline).frame(height: 0.6)

            inlineEditForm(isDraft: true, targetProfile: nil)
        }
        .surfaceCard(palette: p, cornerRadius: 24)
        .overlay(alignment: .top) {
            Rectangle().fill(p.accent).frame(height: 3.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: p.accent.opacity(p.isDark ? 0.22 : 0.14), radius: 28, y: 14)
    }

    private func inlineEditForm(isDraft: Bool, targetProfile: ProfileSubscription?) -> some View {
        let isURL = isDraft || targetProfile?.sourceType == .url
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("配置名称")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(p.ink2)
                TextField("留空将自动使用订阅域名或文件名", text: $formName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(p.ink1)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(p.wellBackground)
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                    )
            }

            if isURL {
                VStack(alignment: .leading, spacing: 5) {
                    Text("订阅链接（HTTP / HTTPS）")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(p.ink2)
                    HStack(spacing: 8) {
                        TextField("https://example.com/clash/subscription", text: $formURL)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(p.ink1)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(p.wellBackground)
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                            )
                        miniOutlineButton("粘贴") {
                            if let str = NSPasteboard.general.string(forType: .string) {
                                formURL = str.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Text("自动更新")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.ink2)
                    MachinedSwitch(isOn: $formAutoUpdate).scaleEffect(0.88)
                    Picker("", selection: $formIntervalHours) {
                        Text("每 6 小时").tag(6)
                        Text("每 12 小时").tag(12)
                        Text("每 24 小时").tag(24)
                        Text("每 48 小时").tag(48)
                    }
                    .labelsHidden()
                    .frame(width: 110)
                    .disabled(!formAutoUpdate)
                    Spacer()
                }
            }

            HStack(spacing: 8) {
                if isDraft {
                    Button {
                        if let newId = state.importLocalYAMLPanel(),
                           let idx = state.profiles.firstIndex(where: { $0.id == newId }) {
                            isAddingDraft = false
                            focusedIndex = idx
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.text")
                            Text("改为导入本地 YAML 文件…")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.accent)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    isAddingDraft = false
                    editingProfileId = nil
                } label: {
                    Text("取消")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7.5)
                }
                .buttonStyle(.plain)
                .disabled(isSavingForm)

                Button {
                    submitForm(isDraft: isDraft, targetProfile: targetProfile)
                } label: {
                    HStack(spacing: 6) {
                        if isSavingForm {
                            ProgressView().controlSize(.mini).tint(.white)
                        }
                        Text(isDraft ? "拉取并添加" : "保存更改")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7.5)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
                .disabled(isSavingForm)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    // MARK: - Bottom Floating Capsule Pager

    private var pagerBar: some View {
        let count = state.profiles.count
        let enabled = count > 1 && editingProfileId == nil
        return HStack(spacing: 10) {
            Button { stepCarousel(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(enabled ? p.ink2 : p.ink3.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(enabled ? p.hoverFill : .clear))
            }
            .buttonStyle(.plain)
            .disabled(!enabled)

            Text("\(count == 0 ? 0 : safeIndex + 1) / \(count)")
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(p.ink2)
                .frame(minWidth: 46)

            Button { stepCarousel(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(enabled ? p.ink2 : p.ink3.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(enabled ? p.hoverFill : .clear))
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(p.pillBackground)
                .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7))
                .shadow(color: p.cardShadow, radius: 10, y: 4)
        )
    }

    // MARK: - YAML Preview & Edit Sheet

    private func yamlPreviewSheet(for profile: ProfileSubscription) -> some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("配置预览 · \(profile.displayName)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(p.ink1)
                    Text("\(profile.localFileName) · \(previewYAMLText.components(separatedBy: .newlines).count) 行")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(p.ink3)
                }
                Spacer()
                Button("复制全部") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(previewYAMLText, forType: .string)
                    state.showToast("已复制 YAML 内容")
                }
                Button("保存修改") {
                    if state.saveEditedProfileYAML(profile, content: previewYAMLText) {
                        previewProfile = nil
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("关闭") {
                    previewProfile = nil
                }
            }
            .padding(16)

            Divider()

            TextEditor(text: $previewYAMLText)
                .font(.system(size: 12, design: .monospaced))
                .padding(8)
        }
        .frame(width: 720, height: 520)
    }

    // MARK: - Empty State

    private var emptyProfilesState: some View {
        VStack(spacing: 14) {
            TintedIconBadge(color: p.accent, systemName: "folder.badge.plus", isDark: p.isDark, size: 56)
            Text("尚未添加任何配置")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(p.ink1)
            Text("支持拉取 Clash / Mihomo 订阅链接（自动解析流量与到期时间），或直接导入本地 YAML 配置文件。")
                .font(.system(size: 13))
                .foregroundStyle(p.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            HStack(spacing: 10) {
                Button { startAddSubscription() } label: {
                    Text("+ 添加订阅链接")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)

                Button {
                    _ = state.importLocalYAMLPanel()
                } label: {
                    Text("导入本地 YAML")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .surfaceCard(palette: p, cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    // MARK: - Helpers & Form Actions

    private func startAddSubscription() {
        formName = ""
        formURL = ""
        formAutoUpdate = true
        formIntervalHours = 24
        editingProfileId = nil
        isAddingDraft = true
        isExpanded = true
    }

    private func beginEdit(_ profile: ProfileSubscription) {
        formName = profile.label
        formURL = profile.url
        formAutoUpdate = profile.autoUpdate
        formIntervalHours = profile.autoUpdateHours
        isAddingDraft = false
        editingProfileId = profile.id
        isExpanded = true
    }

    private func openPreview(_ profile: ProfileSubscription) {
        previewYAMLText = state.readProfileYAML(profile)
        previewProfile = profile
    }

    private func submitForm(isDraft: Bool, targetProfile: ProfileSubscription?) {
        isSavingForm = true
        Task {
            defer { isSavingForm = false }
            if isDraft {
                let ok = await state.addSubscriptionProfile(
                    label: formName,
                    url: formURL,
                    autoUpdate: formAutoUpdate,
                    autoUpdateHours: formIntervalHours
                )
                if ok {
                    isAddingDraft = false
                    focusedIndex = max(0, state.profiles.count - 1)
                }
            } else if let targetProfile {
                let ok = await state.updateProfileMetadata(
                    id: targetProfile.id,
                    label: formName,
                    url: formURL,
                    autoUpdate: formAutoUpdate,
                    autoUpdateHours: formIntervalHours
                )
                if ok {
                    editingProfileId = nil
                }
            }
        }
    }

    private func stepCarousel(_ delta: Int) {
        let count = state.profiles.count
        guard count > 1 else { return }
        withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
            focusedIndex = (safeIndex + delta + count) % count
            isExpanded = true
            showFullURL = false
        }
    }

    private func syncFocusToActiveProfile() {
        if let activeId = state.activeProfileId,
           let idx = state.profiles.firstIndex(where: { $0.id == activeId }) {
            withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
                focusedIndex = idx
            }
        }
    }

    private func profileBadge(_ label: String, color: Color, dot: Bool = false) -> some View {
        HStack(spacing: 5) {
            if dot {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
            }
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(color.opacity(0.12)))
    }

    private func iconCircleButton(symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(p.ink3)
                .frame(width: 28, height: 28)
                .background(Circle().fill(p.hoverFill))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func miniOutlineButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(p.ink2)
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(p.thumbBackground)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                )
        }
        .buttonStyle(.plain)
    }

    private func miniStatTile(icon: String, color: Color, label: String, value: String) -> some View {
        HStack(spacing: 8) {
            TintedIconBadge(color: color, systemName: icon, isDark: p.isDark, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(p.ink3)
                Text(value)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.ink1)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(p.wellBackground)
        )
    }

    private func metaKV(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundStyle(p.ink3)
            Text(value).font(.system(size: 11.5, weight: .semibold, design: .monospaced)).foregroundStyle(p.ink1)
        }
    }

    private func maskedURL(_ raw: String) -> String {
        guard let url = URL(string: raw), let host = url.host else { return raw }
        let scheme = url.scheme ?? "https"
        return "\(scheme)://\(host)/••••••"
    }
}
