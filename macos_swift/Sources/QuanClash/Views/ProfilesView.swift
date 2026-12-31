import AppKit
import SwiftUI

// MARK: - Profiles Configuration Page (Single Hero Frosted Folder + Pop-Out Expanded Edit Card)

struct ProfilesView: View {
    @Bindable var state: AppState
    var initialPopoutProfileId: UUID? = nil
    var initialPreviewHoverSlot: Int? = nil

    // Currently popped-out card for expanded detail & editing (nil = browsing clean folder)
    @State private var poppedProfileId: UUID? = nil
    @State private var isAddingDraft: Bool = false
    @State private var showFullURL: Bool = false
    @State private var isFanPinned: Bool = false

    // Single-click vs Double-click disambiguation (prevents edit card flashing on double-click!)
    @State private var lastTappedCardId: String? = nil
    @State private var lastTapTimestamp: Date = .distantPast
    @State private var pendingSingleTapTask: Task<Void, Never>? = nil

    // Expanded Card Inline Edit Form Fields
    @State private var formName: String = ""
    @State private var formURL: String = ""
    @State private var formAutoUpdate: Bool = true
    @State private var formIntervalHours: Int = 24
    @State private var isSavingForm: Bool = false

    // YAML Preview Sheet & Delete Confirmation
    @State private var previewProfile: ProfileSubscription? = nil
    @State private var previewYAMLText: String = ""
    @State private var deleteCandidate: ProfileSubscription? = nil

    @State private var containerSize: CGSize = CGSize(width: 960, height: 680)

    private var p: ThemePalette { state.palette }

    private var activeProfile: ProfileSubscription? {
        if let activeId = state.activeProfileId,
           let match = state.profiles.first(where: { $0.id == activeId }) {
            return match
        }
        return state.profiles.first
    }

    private var poppedProfile: ProfileSubscription? {
        guard let pid = poppedProfileId else { return nil }
        return state.profiles.first(where: { $0.id == pid })
    }

    private var isPopoutOpen: Bool {
        isAddingDraft || poppedProfile != nil
    }

    var body: some View {
        ZStack {
            // Subtle tactile dot-matrix desk across the full viewport
            FrostedDeskDotMatrix(palette: p)
                .ignoresSafeArea()

            // Main Clean Folder Canvas
            VStack(spacing: 0) {
                topActionHeader
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                if let err = state.profileErrorMessage {
                    errorBanner(err)
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                }

                Spacer(minLength: 12)

                if state.profiles.isEmpty && !isAddingDraft {
                    emptyProfilesState
                } else {
                    heroFolderStage
                }

                Spacer(minLength: 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .blur(radius: isPopoutOpen ? 3.5 : 0)
            .scaleEffect(isPopoutOpen ? 0.975 : 1.0)
            .animation(.spring(response: 0.42, dampingFraction: 0.82), value: isPopoutOpen)

            // Dimmed Scrim + Popped-Out Zoomed Profile Edit Card
            if isPopoutOpen {
                Color.black
                    .opacity(p.isDark ? 0.56 : 0.24)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        closePopout()
                    }
                    .zIndex(40)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack {
                        Spacer(minLength: 24)
                        if isAddingDraft {
                            let tone = ProfileCardTone.tone(
                                at: state.profiles.count,
                                palette: p,
                                isActive: true
                            )
                            popoutExpandedCard(profile: nil, tone: tone)
                        } else if let target = poppedProfile {
                            let idx = state.profiles.firstIndex(where: { $0.id == target.id }) ?? 0
                            let tone = ProfileCardTone.tone(
                                at: idx,
                                palette: p,
                                isActive: state.activeProfileId == target.id
                            )
                            popoutExpandedCard(profile: target, tone: tone)
                        }
                        Spacer(minLength: 24)
                    }
                    .frame(minHeight: max(500, containerSize.height))
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 24)
                .transition(
                    .asymmetric(
                        insertion: .scale(scale: 0.72)
                            .combined(with: .offset(y: 42))
                            .combined(with: .opacity),
                        removal: .scale(scale: 0.78)
                            .combined(with: .offset(y: 34))
                            .combined(with: .opacity)
                    )
                )
                .zIndex(50)
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { containerSize = geo.size }
                    .onChange(of: geo.size) { _, newSize in containerSize = newSize }
            }
        )
        .onAppear {
            if let initId = initialPopoutProfileId,
               let target = state.profiles.first(where: { $0.id == initId }) {
                openPopoutEdit(for: target, animated: false)
            }
        }
        .onExitCommand {
            if isPopoutOpen {
                closePopout()
            }
        }
        .onDisappear {
            pendingSingleTapTask?.cancel()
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
                if poppedProfileId == target.id {
                    poppedProfileId = nil
                }
                state.deleteProfile(target.id)
                deleteCandidate = nil
            }
        } message: { target in
            Text("将永久删除「\(target.displayName)」及其本地 YAML 与关联链式代理配置。")
        }
    }

    // MARK: - Top Action Header

    private var topActionHeader: some View {
        HStack(spacing: 10) {
            Text("订阅与本地配置")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.ink1)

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
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8)
                        )
                        .shadow(color: p.accent.opacity(0.28), radius: 8, y: 3)
                )
            }
            .buttonStyle(.plain)

            Button {
                if let newId = state.importLocalYAMLPanel(),
                   let imported = state.profiles.first(where: { $0.id == newId }) {
                    openPopoutEdit(for: imported, animated: true)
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
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(p.isDark ? Color.white.opacity(0.16) : Color.white.opacity(0.88), lineWidth: 0.9)
                        )
                        .shadow(color: p.cardShadow, radius: 6, y: 2)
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
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(p.isDark ? Color.white.opacity(0.16) : Color.white.opacity(0.88), lineWidth: 0.9)
                            )
                            .shadow(color: p.cardShadow, radius: 6, y: 2)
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
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(p.red.opacity(0.09))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(p.red.opacity(0.28), lineWidth: 0.8)
                )
        )
    }

    // MARK: - Centered Single Hero Frosted Folder (Active Profile Always at Front)

    private var heroFolderStage: some View {
        let availW = max(360, containerSize.width - 64)
        let folderW = min(540, max(360, availW - 140))
        let folderH = (folderW * 0.59).rounded()
        let cards = buildOrderedProfileCards()
        let frontTone = cards.last?.tone ?? ProfileCardTone.tone(at: 0, palette: p, isActive: true)
        let isAnyUpdating = !state.updatingProfileIds.isEmpty || isSavingForm

        let totalLabel = String(format: "%02d", state.profiles.count)
        let pocketSubtitle: String = {
            if isAnyUpdating {
                return "\(totalLabel)  /  SYNCING…"
            }
            if let active = activeProfile {
                return "\(totalLabel)  /  使用中 · \(active.displayName)"
            }
            return "\(totalLabel)  /  PROFILES"
        }()

        return VStack(spacing: 20) {
            HeroFrostedFolderView(
                folderTitle: "配置夹",
                folderSubtitle: pocketSubtitle,
                frontTone: frontTone,
                hasActiveProfile: activeProfile != nil,
                isUpdating: isAnyUpdating,
                isFanPinned: isFanPinned || initialPreviewHoverSlot != nil,
                poppedCardId: poppedProfileId?.uuidString,
                initialHoveredCardId: {
                    if let slot = initialPreviewHoverSlot, slot >= 0, slot < cards.count {
                        return cards[slot].id
                    }
                    return nil
                }(),
                folderWidth: folderW,
                folderHeight: folderH,
                sideOverflow: 88,
                topHeadroom: 132,
                bottomShadowPad: 20,
                palette: p,
                cards: cards,
                onInteractCard: { card in
                    handleCardClickWithDisambiguation(card)
                },
                onPullOutCard: { card in
                    if let pid = card.profileId,
                       let profile = state.profiles.first(where: { $0.id == pid }) {
                        pendingSingleTapTask?.cancel()
                        openPopoutEdit(for: profile, animated: true)
                    }
                },
                onToggleFan: {
                    withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                        isFanPinned.toggle()
                    }
                },
                onTapAddSquircle: {
                    startAddSubscription()
                }
            )

            // Clean Profile Pill Strip below folder (Single-click = Edit popout, Double-click = Set Active & Front!)
            if state.profiles.count > 1 {
                profileQuickPillRail
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var profileQuickPillRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(state.profiles.enumerated()), id: \.element.id) { idx, profile in
                    let isActive = state.activeProfileId == profile.id
                    let tone = ProfileCardTone.tone(at: idx, palette: p, isActive: isActive)
                    let cardItem = makeCardItem(
                        profile: profile,
                        tone: tone,
                        isActive: isActive,
                        isFront: isActive,
                        isUpdating: state.updatingProfileIds.contains(profile.id)
                    )

                    HStack(spacing: 6) {
                        Circle()
                            .fill(isActive ? Color(hex: "#28C840") : tone.surfaceTop)
                            .frame(width: 6.5, height: 6.5)
                        Text(profile.displayName)
                            .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? p.ink1 : p.ink2)
                            .lineLimit(1)
                        if isActive {
                            Text("使用中")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(p.green)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(
                                isActive
                                    ? (p.isDark ? Color.white.opacity(0.12) : Color.white.opacity(0.94))
                                    : (p.isDark ? Color.white.opacity(0.05) : Color.white.opacity(0.62))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isActive ? tone.accent.opacity(0.55) : p.cardBorder,
                                        lineWidth: isActive ? 1.0 : 0.7
                                    )
                            )
                            .shadow(color: isActive ? p.cardShadow : .clear, radius: 6, y: 2)
                    )
                    .contentShape(Capsule())
                    .onTapGesture {
                        handleCardClickWithDisambiguation(cardItem)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .frame(minWidth: min(640, max(320, containerSize.width - 80)), alignment: .center)
        }
        .frame(maxWidth: 680)
    }

    /// Orders cards back (index 0) -> front (last, `最表面`).
    /// Active profile (`state.activeProfileId`) is ALWAYS placed at the very front!
    private func buildOrderedProfileCards() -> [FolderProfileCardItem] {
        var backCards: [FolderProfileCardItem] = []
        var frontCard: FolderProfileCardItem? = nil

        let frontId = activeProfile?.id
        for (idx, profile) in state.profiles.enumerated() {
            let isActive = state.activeProfileId == profile.id
            let isFront = (profile.id == frontId)
            let isUpdating = state.updatingProfileIds.contains(profile.id)
            let tone = ProfileCardTone.tone(at: idx, palette: p, isActive: isActive)
            let item = makeCardItem(
                profile: profile,
                tone: tone,
                isActive: isActive,
                isFront: isFront,
                isUpdating: isUpdating
            )
            if isFront {
                frontCard = item
            } else {
                backCards.append(item)
            }
        }

        if backCards.count > 4 {
            backCards = Array(backCards.prefix(4))
        }
        if let frontCard {
            backCards.append(frontCard)
        }
        return backCards
    }

    private func makeCardItem(
        profile: ProfileSubscription,
        tone: ProfileCardTone,
        isActive: Bool,
        isFront: Bool,
        isUpdating: Bool
    ) -> FolderProfileCardItem {
        let rightTag: String
        let leftSubline: String
        let progress: Double?

        if profile.sourceType == .file {
            rightTag = "本地 YAML · \(profile.nodeCount) 节点"
            leftSubline = profile.localFileName
            progress = nil
        } else if let info = profile.subscriptionInfo, info.hasTraffic {
            let remPct = String(format: "%.1f%%", info.remainingPercent)
            let days = info.daysRemaining.map { "\($0) 天" } ?? "长期"
            rightTag = "剩 \(remPct) · \(days)"
            leftSubline = "\(ByteFormatter.string(bytes: info.usedBytes)) / \(ByteFormatter.string(bytes: info.totalBytes))  ·  \(profile.nodeCount) 节点"
            progress = info.usedPercent / 100.0
        } else {
            rightTag = "远程订阅 · \(profile.nodeCount) 节点"
            leftSubline = URL(string: profile.url)?.host ?? "未提供流量信息"
            progress = nil
        }

        return FolderProfileCardItem(
            id: profile.id.uuidString,
            profileId: profile.id,
            title: profile.displayName,
            rightTag: isUpdating ? "刷新中…" : rightTag,
            leftSubline: leftSubline,
            progressFraction: progress,
            isActive: isActive,
            isFront: isFront,
            isUpdating: isUpdating,
            tone: tone
        )
    }

    /// Clean 220ms Single-Click vs Double-Click Disambiguator:
    /// - Single-click -> pops card out & expands detail/edit view
    /// - Double-click -> cancels single-click, activates profile & moves it smoothly to the front!
    private func handleCardClickWithDisambiguation(_ card: FolderProfileCardItem) {
        guard let pid = card.profileId,
              let profile = state.profiles.first(where: { $0.id == pid }) else {
            return
        }
        let now = Date()
        let isSecondTap = (lastTappedCardId == card.id) && (now.timeIntervalSince(lastTapTimestamp) < 0.28)

        if isSecondTap {
            pendingSingleTapTask?.cancel()
            pendingSingleTapTask = nil
            lastTappedCardId = nil
            lastTapTimestamp = .distantPast

            // Double-click: Set as Current & Move Smoothly to Front!
            withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                if state.activeProfileId != pid {
                    state.activateProfile(pid)
                } else {
                    state.showToast("「\(profile.displayName)」已是当前启用的配置")
                }
            }
        } else {
            lastTappedCardId = card.id
            lastTapTimestamp = now
            pendingSingleTapTask?.cancel()
            pendingSingleTapTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 230_000_000)
                guard !Task.isCancelled else { return }
                openPopoutEdit(for: profile, animated: true)
            }
        }
    }

    // MARK: - Popped-Out Zoomed Card (Detailed Info + Direct Inline Editing)

    private func popoutExpandedCard(
        profile: ProfileSubscription?,
        tone: ProfileCardTone
    ) -> some View {
        let isDraft = (profile == nil)
        let isActive = profile != nil && state.activeProfileId == profile?.id
        let isUpdating = profile != nil && state.updatingProfileIds.contains(profile!.id)
        let isURL = isDraft || profile?.sourceType == .url
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        return VStack(alignment: .leading, spacing: 0) {
            // 1. Chromatic Card Top Header (compact & snug via .background, zero vertical stretch!)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    headerWhitePill(
                        isDraft ? "新建订阅" : (profile!.sourceType == .url ? "远程订阅" : "本地 YAML")
                    )
                    if let profile {
                        headerWhitePill(
                            isActive ? "使用中" : "未启用",
                            dotColor: isActive ? Color(hex: "#39E568") : nil
                        )
                        Text("·  \(ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.82))
                    }

                    Spacer()

                    if let profile {
                        if !isActive {
                            Button {
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                                    state.activateProfile(profile.id)
                                }
                            } label: {
                                HStack(spacing: 4.5) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("设为当前")
                                        .font(.system(size: 11.5, weight: .semibold))
                                }
                                .foregroundStyle(Color(hex: "#18181D"))
                                .padding(.horizontal, 11)
                                .frame(height: 28)
                                .background(Capsule().fill(Color.white.opacity(0.95)))
                            }
                            .buttonStyle(.plain)
                        }

                        if profile.sourceType == .url {
                            Button {
                                Task { await state.updateRemoteProfile(profile.id) }
                            } label: {
                                HStack(spacing: 4) {
                                    if isUpdating {
                                        ProgressView().controlSize(.mini).tint(.white)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 11, weight: .semibold))
                                    }
                                    Text(isUpdating ? "刷新中" : "刷新")
                                        .font(.system(size: 11.5, weight: .semibold))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(Capsule().fill(Color.white.opacity(0.20)))
                            }
                            .buttonStyle(.plain)
                            .disabled(isUpdating)
                        }

                        Button { openPreview(profile) } label: {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color.white.opacity(0.20)))
                        }
                        .buttonStyle(.plain)
                        .help("预览 / 编辑 YAML")
                    }

                    Button { closePopout() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Color.black.opacity(0.22)))
                    }
                    .buttonStyle(.plain)
                    .help("收起回到文件夹 (ESC)")
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(
                        formName.trimmingCharacters(in: .whitespaces).isEmpty
                            ? (profile?.displayName ?? "新建订阅配置")
                            : formName
                    )
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                    Spacer()

                    if let profile {
                        Text("\(profile.nodeCount) 个节点 · \(max(1, profile.groupCount)) 策略组")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.86))
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(
                ZStack {
                    LinearGradient(
                        colors: [tone.surfaceTop, tone.surfaceBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [tone.glowAccent.opacity(0.45), .clear],
                        center: UnitPoint(x: 0.88, y: 0.18),
                        startRadius: 4,
                        endRadius: 260
                    )
                }
            )

            // 2. Frosted Body: Telemetry Summary (Existing Profile) + Direct Inline Editor
            VStack(alignment: .leading, spacing: 14) {
                if let profile {
                    popoutTelemetrySection(profile: profile, isActive: isActive, tone: tone)
                    Rectangle().fill(p.hairline).frame(height: 0.6)
                }

                // Inline Editable Fields (always open & ready to edit!)
                VStack(alignment: .leading, spacing: 12) {
                    Text(isDraft ? "填写配置信息" : "编辑配置信息")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.ink2)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("配置名称")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(p.ink3)
                            TextField("留空将自动使用订阅域名或文件名", text: $formName)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13))
                                .foregroundStyle(p.ink1)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(p.wellBackground)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(p.cardBorder, lineWidth: 0.75)
                                        )
                                )
                        }
                        .frame(maxWidth: 230)

                        if isURL {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("订阅链接（HTTP / HTTPS）")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(p.ink3)
                                HStack(spacing: 6) {
                                    if showFullURL || isDraft {
                                        TextField("https://example.com/clash/subscription", text: $formURL)
                                            .textFieldStyle(.plain)
                                            .font(.system(size: 12, design: .monospaced))
                                            .foregroundStyle(p.ink1)
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 8.5)
                                            .background(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(p.wellBackground)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .strokeBorder(p.cardBorder, lineWidth: 0.75)
                                                    )
                                            )
                                    } else {
                                        Text(maskedURL(formURL))
                                            .font(.system(size: 12, design: .monospaced))
                                            .foregroundStyle(p.ink2)
                                            .lineLimit(1)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 8.5)
                                            .background(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(p.wellBackground)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .strokeBorder(p.cardBorder, lineWidth: 0.75)
                                                    )
                                            )
                                            .onTapGesture { showFullURL = true }
                                    }

                                    if !isDraft {
                                        iconCircleButton(
                                            symbol: showFullURL ? "eye" : "eye.slash",
                                            help: showFullURL ? "隐藏链接" : "显示并编辑完整链接"
                                        ) {
                                            showFullURL.toggle()
                                        }
                                        miniOutlineButton("复制") {
                                            NSPasteboard.general.clearContents()
                                            NSPasteboard.general.setString(formURL, forType: .string)
                                            state.showToast("已复制订阅链接")
                                        }
                                    }
                                    miniOutlineButton("粘贴") {
                                        if let str = NSPasteboard.general.string(forType: .string) {
                                            formURL = str.trimmingCharacters(in: .whitespacesAndNewlines)
                                            showFullURL = true
                                        }
                                    }
                                }
                            }
                        } else if let profile {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("本地 YAML 文件")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(p.ink3)
                                HStack(spacing: 8) {
                                    Text(profile.originalFilePath ?? profile.localFileName)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(p.ink2)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8.5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(p.wellBackground)
                                        )
                                    miniOutlineButton("替换文件") {
                                        state.replaceLocalYAMLPanel(for: profile.id)
                                    }
                                }
                            }
                        }
                    }

                    // Auto-Update Row + Footer Action Buttons
                    HStack(spacing: 12) {
                        if isURL {
                            Text("自动更新")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.ink2)
                            MachinedSwitch(isOn: $formAutoUpdate).scaleEffect(0.86)
                            Picker("", selection: $formIntervalHours) {
                                Text("每 6 小时").tag(6)
                                Text("每 12 小时").tag(12)
                                Text("每 24 小时").tag(24)
                                Text("每 48 小时").tag(48)
                            }
                            .labelsHidden()
                            .frame(width: 108)
                            .disabled(!formAutoUpdate)
                        }

                        if isDraft {
                            Button {
                                if let newId = state.importLocalYAMLPanel() {
                                    isAddingDraft = false
                                    poppedProfileId = newId
                                    if let pObj = state.profiles.first(where: { $0.id == newId }) {
                                        openPopoutEdit(for: pObj, animated: true)
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc.text")
                                    Text("改为导入本地 YAML…")
                                }
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(p.accent)
                            }
                            .buttonStyle(.plain)
                        } else if let profile {
                            Button { deleteCandidate = profile } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "trash")
                                    Text("删除")
                                }
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(p.red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(p.red.opacity(0.09))
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button { closePopout() } label: {
                            Text("取消")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(p.ink2)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7.5)
                        }
                        .buttonStyle(.plain)
                        .disabled(isSavingForm)

                        Button {
                            submitForm(isDraft: isDraft, targetProfile: profile)
                        } label: {
                            HStack(spacing: 6) {
                                if isSavingForm {
                                    ProgressView().controlSize(.mini).tint(.white)
                                }
                                Text(isDraft ? "拉取并添加" : "保存更改")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(tone.accent)
                                    .shadow(color: tone.accent.opacity(0.32), radius: 8, y: 3)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isSavingForm)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
        }
        .frame(maxWidth: 660)
        .background(
            shape.fill(
                LinearGradient(
                    colors: p.isDark
                        ? (p.mode == .oled
                            ? [Color(hex: "#14151E"), Color(hex: "#0C0D12")]
                            : [Color(hex: "#1F2230"), Color(hex: "#151722")])
                        : [Color.white.opacity(0.96), Color(hex: "#FBFBFF").opacity(0.98)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        )
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(p.isDark ? 0.36 : 0.96),
                        Color.white.opacity(p.isDark ? 0.12 : 0.55)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.2
            )
        )
        .shadow(
            color: Color.black.opacity(p.isDark ? 0.65 : 0.22),
            radius: 42,
            y: 22
        )
        .shadow(
            color: tone.accent.opacity(p.isDark ? 0.22 : 0.14),
            radius: 26,
            y: 12
        )
    }

    private func popoutTelemetrySection(
        profile: ProfileSubscription,
        isActive: Bool,
        tone: ProfileCardTone
    ) -> some View {
        let info = profile.subscriptionInfo
        let currentNodeLabel = isActive && !state.currentActiveNodeName.isEmpty ? state.currentActiveNodeName : "—"
        let groupLabel = isActive ? (state.primarySelectorGroup?.name ?? "—") : (profile.currentGroupName ?? "—")

        return VStack(alignment: .leading, spacing: 10) {
            if let info, info.hasTraffic {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("\(ByteFormatter.string(bytes: info.usedBytes)) / \(ByteFormatter.string(bytes: info.totalBytes))")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Spacer()
                        Text(String(format: "剩余 %.1f%% · 已用 %.1f%%", info.remainingPercent, info.usedPercent))
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tone.accent)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(tone.accent.opacity(0.16))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [tone.accent, tone.surfaceBottom],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, g.size.width * CGFloat(info.usedPercent / 100.0)))
                        }
                    }
                    .frame(height: 6.5)

                    HStack(spacing: 16) {
                        metaKV("到期时间", info.expireDate.map(ByteFormatter.dateOnly) ?? "长期有效")
                        metaKV("剩余天数", info.daysRemaining.map { "\($0) 天" } ?? "不限")
                        metaKV("上次更新", ByteFormatter.relativeUpdateString(from: profile.lastUpdateDate))
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tone.accent.opacity(p.isDark ? 0.11 : 0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(tone.accent.opacity(0.18), lineWidth: 0.7)
                        )
                )
            }

            HStack(spacing: 8) {
                miniStatTile(icon: "globe", color: tone.accent, label: "节点数", value: "\(profile.nodeCount)")
                miniStatTile(icon: "scope", color: p.green, label: "当前节点", value: currentNodeLabel)
                miniStatTile(icon: "list.bullet", color: p.blue, label: "策略组", value: groupLabel)
                miniStatTile(icon: "clock", color: p.orange, label: "自动更新", value: profile.autoUpdateSummary)
            }
        }
    }

    private func headerWhitePill(_ label: String, dotColor: Color? = nil) -> some View {
        HStack(spacing: 5) {
            if let dotColor {
                Circle().fill(dotColor).frame(width: 6, height: 6)
            }
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.white.opacity(0.20)))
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

    // MARK: - Empty State (Single Empty Frosted Folder)

    private var emptyProfilesState: some View {
        let tone = ProfileCardTone.tone(at: 0, palette: p, isActive: true)
        return VStack(spacing: 20) {
            HeroFrostedFolderView(
                folderTitle: "配置夹",
                folderSubtitle: "00  /  尚未添加配置",
                frontTone: tone,
                hasActiveProfile: false,
                isUpdating: false,
                isFanPinned: false,
                poppedCardId: nil,
                folderWidth: 440,
                folderHeight: 256,
                sideOverflow: 56,
                topHeadroom: 64,
                bottomShadowPad: 18,
                palette: p,
                cards: [],
                onInteractCard: { _ in startAddSubscription() },
                onPullOutCard: { _ in startAddSubscription() },
                onToggleFan: { startAddSubscription() },
                onTapAddSquircle: { startAddSubscription() }
            )

            HStack(spacing: 10) {
                Button { startAddSubscription() } label: {
                    Text("+ 添加订阅链接")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(p.isDark ? p.accent : Color(hex: "#1C1C21"))
                        )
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
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Helpers & Actions

    private func startAddSubscription() {
        pendingSingleTapTask?.cancel()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
            formName = ""
            formURL = ""
            formAutoUpdate = true
            formIntervalHours = 24
            showFullURL = true
            poppedProfileId = nil
            isAddingDraft = true
        }
    }

    private func openPopoutEdit(for profile: ProfileSubscription, animated: Bool) {
        let apply = {
            formName = profile.label
            formURL = profile.url
            formAutoUpdate = profile.autoUpdate
            formIntervalHours = profile.autoUpdateHours
            showFullURL = false
            isAddingDraft = false
            poppedProfileId = profile.id
        }
        if animated {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                apply()
            }
        } else {
            apply()
        }
    }

    private func closePopout() {
        pendingSingleTapTask?.cancel()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            isAddingDraft = false
            poppedProfileId = nil
            showFullURL = false
        }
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
                    closePopout()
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
                    closePopout()
                }
            }
        }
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
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(p.cardBorder, lineWidth: 0.7)
                        )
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
        .padding(.vertical, 7.5)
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

// MARK: - Tactile Dot-Matrix Canvas Backdrop

private struct FrostedDeskDotMatrix: View {
    let palette: ThemePalette

    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 18
            let dotColor = palette.isDark
                ? Color.white.opacity(palette.mode == .oled ? 0.052 : 0.068)
                : Color(hex: "#1E2235").opacity(0.062)
            var y: CGFloat = 10
            while y < size.height {
                var x: CGFloat = 10
                while x < size.width {
                    let rect = CGRect(x: x - 0.85, y: y - 0.85, width: 1.7, height: 1.7)
                    ctx.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += step
                }
                y += step
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Restrained, Clean Color Tones per Profile Card

struct ProfileCardTone {
    let accent: Color
    let surfaceTop: Color
    let surfaceBottom: Color
    let glowAccent: Color
    let backPlateTop: Color
    let backPlateBottom: Color

    static func tone(at index: Int, palette: ThemePalette, isActive: Bool) -> ProfileCardTone {
        let slot = index % 5
        let isDark = palette.isDark

        switch slot {
        case 0:
            let base = isActive ? palette.accent : Color(hex: "#6C5CE7")
            return ProfileCardTone(
                accent: base,
                surfaceTop: base,
                surfaceBottom: Color(hex: "#9B8AF6"),
                glowAccent: Color(hex: "#C5B8FF"),
                backPlateTop: isDark ? Color(hex: "#322A46") : Color(hex: "#EAE6F7"),
                backPlateBottom: isDark ? Color(hex: "#1B1829") : Color(hex: "#DFDAF2")
            )
        case 1:
            return ProfileCardTone(
                accent: Color(hex: "#268A62"),
                surfaceTop: Color(hex: "#237857"),
                surfaceBottom: Color(hex: "#4EB687"),
                glowAccent: Color(hex: "#8EE0B9"),
                backPlateTop: isDark ? Color(hex: "#1F3630") : Color(hex: "#E1EFEA"),
                backPlateBottom: isDark ? Color(hex: "#142220") : Color(hex: "#D5E8E2")
            )
        case 2:
            return ProfileCardTone(
                accent: Color(hex: "#2B6CB0"),
                surfaceTop: Color(hex: "#235C9B"),
                surfaceBottom: Color(hex: "#4F95DC"),
                glowAccent: Color(hex: "#90C8FA"),
                backPlateTop: isDark ? Color(hex: "#1E2E46") : Color(hex: "#E1ECF8"),
                backPlateBottom: isDark ? Color(hex: "#141D2E") : Color(hex: "#D6E4F5")
            )
        case 3:
            return ProfileCardTone(
                accent: Color(hex: "#C25B4B"),
                surfaceTop: Color(hex: "#A8483D"),
                surfaceBottom: Color(hex: "#DC826E"),
                glowAccent: Color(hex: "#F4B4A2"),
                backPlateTop: isDark ? Color(hex: "#422726") : Color(hex: "#F3E4E0"),
                backPlateBottom: isDark ? Color(hex: "#24161A") : Color(hex: "#EAD8D4")
            )
        default:
            return ProfileCardTone(
                accent: Color(hex: "#B57B2C"),
                surfaceTop: Color(hex: "#9C6923"),
                surfaceBottom: Color(hex: "#D8A152"),
                glowAccent: Color(hex: "#F4CE8C"),
                backPlateTop: isDark ? Color(hex: "#3B2E1E") : Color(hex: "#F3ECE0"),
                backPlateBottom: isDark ? Color(hex: "#221B14") : Color(hex: "#EAE0D0")
            )
        }
    }
}

struct FolderProfileCardItem: Identifiable {
    let id: String
    let profileId: UUID?
    let title: String
    let rightTag: String
    let leftSubline: String
    let progressFraction: Double?
    let isActive: Bool
    let isFront: Bool
    let isUpdating: Bool
    let tone: ProfileCardTone
}

// MARK: - C1-Continuous Folder & Elastic Paper Geometry

private func buildBackPlatePath(in rect: CGRect) -> Path {
    let x = rect.minX
    let y = rect.minY
    let w = rect.width
    let h = rect.height
    let rOuter: CGFloat = min(24, w * 0.052)
    let rTab: CGFloat = min(17, w * 0.038)
    let rShelf: CGFloat = min(18, w * 0.040)
    let tabStep: CGFloat = h * 0.080
    let x0: CGFloat = w * 0.35
    let x1: CGFloat = w * 0.455

    var path = Path()
    path.move(to: CGPoint(x: x, y: y + rTab))
    path.addQuadCurve(to: CGPoint(x: x + rTab, y: y), control: CGPoint(x: x, y: y))
    path.addLine(to: CGPoint(x: x + x0, y: y))
    path.addCurve(
        to: CGPoint(x: x + x1, y: y + tabStep),
        control1: CGPoint(x: x + x0 + (x1 - x0) * 0.46, y: y),
        control2: CGPoint(x: x + x1 - (x1 - x0) * 0.46, y: y + tabStep)
    )
    path.addLine(to: CGPoint(x: x + w - rShelf, y: y + tabStep))
    path.addQuadCurve(
        to: CGPoint(x: x + w, y: y + tabStep + rShelf),
        control: CGPoint(x: x + w, y: y + tabStep)
    )
    path.addLine(to: CGPoint(x: x + w, y: y + h - rOuter))
    path.addQuadCurve(to: CGPoint(x: x + w - rOuter, y: y + h), control: CGPoint(x: x + w, y: y + h))
    path.addLine(to: CGPoint(x: x + rOuter, y: y + h))
    path.addQuadCurve(to: CGPoint(x: x, y: y + h - rOuter), control: CGPoint(x: x, y: y + h))
    path.closeSubpath()
    return path
}

private func buildFrontPocketPath(in rect: CGRect) -> Path {
    let x = rect.minX
    let y = rect.minY
    let w = rect.width
    let h = rect.height
    let rOuter: CGFloat = min(24, w * 0.052)
    let rLip: CGFloat = min(16, w * 0.036)
    let yLow: CGFloat = h * 0.425
    let yHigh: CGFloat = h * 0.320
    let p0: CGFloat = w * 0.44
    let p1: CGFloat = w * 0.55

    var path = Path()
    path.move(to: CGPoint(x: x, y: y + yLow + rLip))
    path.addQuadCurve(to: CGPoint(x: x + rLip, y: y + yLow), control: CGPoint(x: x, y: y + yLow))
    path.addLine(to: CGPoint(x: x + p0, y: y + yLow))
    path.addCurve(
        to: CGPoint(x: x + p1, y: y + yHigh),
        control1: CGPoint(x: x + p0 + (p1 - p0) * 0.46, y: y + yLow),
        control2: CGPoint(x: x + p1 - (p1 - p0) * 0.46, y: y + yHigh)
    )
    path.addLine(to: CGPoint(x: x + w - rLip, y: y + yHigh))
    path.addQuadCurve(to: CGPoint(x: x + w, y: y + yHigh + rLip), control: CGPoint(x: x + w, y: y + yHigh))
    path.addLine(to: CGPoint(x: x + w, y: y + h - rOuter))
    path.addQuadCurve(to: CGPoint(x: x + w - rOuter, y: y + h), control: CGPoint(x: x + w, y: y + h))
    path.addLine(to: CGPoint(x: x + rOuter, y: y + h))
    path.addQuadCurve(to: CGPoint(x: x, y: y + h - rOuter), control: CGPoint(x: x, y: y + h))
    path.closeSubpath()
    return path
}

private func buildPocketLipBandPath(in rect: CGRect, bandDepth: CGFloat = 34) -> Path {
    let x = rect.minX
    let y = rect.minY
    let w = rect.width
    let h = rect.height
    let yLow: CGFloat = y + h * 0.425 - 4
    let yHigh: CGFloat = y + h * 0.320 - 4
    let p0: CGFloat = x + w * 0.44
    let p1: CGFloat = x + w * 0.55

    var path = Path()
    path.move(to: CGPoint(x: x - 14, y: yLow))
    path.addLine(to: CGPoint(x: p0, y: yLow))
    path.addCurve(
        to: CGPoint(x: p1, y: yHigh),
        control1: CGPoint(x: p0 + (p1 - p0) * 0.46, y: yLow),
        control2: CGPoint(x: p1 - (p1 - p0) * 0.46, y: yHigh)
    )
    path.addLine(to: CGPoint(x: x + w + 14, y: yHigh))
    path.addLine(to: CGPoint(x: x + w + 14, y: yHigh + bandDepth))
    path.addLine(to: CGPoint(x: p1, y: yHigh + bandDepth))
    path.addCurve(
        to: CGPoint(x: p0, y: yLow + bandDepth),
        control1: CGPoint(x: p1 - (p1 - p0) * 0.46, y: yHigh + bandDepth),
        control2: CGPoint(x: p0 + (p1 - p0) * 0.46, y: yLow + bandDepth)
    )
    path.addLine(to: CGPoint(x: x - 14, y: yLow + bandDepth))
    path.closeSubpath()
    return path
}

private func buildElasticPaperPath(size: CGSize, cornerRadius: CGFloat = 16, bend: CGFloat = 0) -> Path {
    let w = size.width
    let h = size.height
    let r = min(cornerRadius, min(w, h) * 0.18)
    let bow = bend

    var path = Path()
    path.move(to: CGPoint(x: 0, y: r))
    path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
    path.addQuadCurve(to: CGPoint(x: w - r, y: 0), control: CGPoint(x: w * 0.5, y: -bow))
    path.addQuadCurve(to: CGPoint(x: w, y: r), control: CGPoint(x: w, y: 0))
    path.addQuadCurve(to: CGPoint(x: w, y: h - r), control: CGPoint(x: w + bow * 0.24, y: h * 0.44))
    path.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
    path.addLine(to: CGPoint(x: r, y: h))
    path.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
    path.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: -bow * 0.24, y: h * 0.44))
    path.closeSubpath()
    return path
}

// MARK: - Per-Card Smooth Hover-Draw Vector (Independent Simultaneous Cross-Slide)

struct HoverPullVector: VectorArithmetic, Equatable {
    var s0: CGFloat = 0
    var s1: CGFloat = 0
    var s2: CGFloat = 0
    var s3: CGFloat = 0
    var s4: CGFloat = 0

    static var zero: HoverPullVector { HoverPullVector() }

    var magnitudeSquared: Double {
        Double(s0 * s0 + s1 * s1 + s2 * s2 + s3 * s3 + s4 * s4)
    }

    mutating func scale(by rhs: Double) {
        let r = CGFloat(rhs)
        s0 *= r
        s1 *= r
        s2 *= r
        s3 *= r
        s4 *= r
    }

    static func + (lhs: HoverPullVector, rhs: HoverPullVector) -> HoverPullVector {
        HoverPullVector(
            s0: lhs.s0 + rhs.s0,
            s1: lhs.s1 + rhs.s1,
            s2: lhs.s2 + rhs.s2,
            s3: lhs.s3 + rhs.s3,
            s4: lhs.s4 + rhs.s4
        )
    }

    static func - (lhs: HoverPullVector, rhs: HoverPullVector) -> HoverPullVector {
        HoverPullVector(
            s0: lhs.s0 - rhs.s0,
            s1: lhs.s1 - rhs.s1,
            s2: lhs.s2 - rhs.s2,
            s3: lhs.s3 - rhs.s3,
            s4: lhs.s4 - rhs.s4
        )
    }

    subscript(_ index: Int) -> CGFloat {
        get {
            switch index {
            case 0: return s0
            case 1: return s1
            case 2: return s2
            case 3: return s3
            case 4: return s4
            default: return 0
            }
        }
        set {
            switch index {
            case 0: s0 = newValue
            case 1: s1 = newValue
            case 2: s2 = newValue
            case 3: s3 = newValue
            case 4: s4 = newValue
            default: break
            }
        }
    }

    static func target(cards: [FolderProfileCardItem], hoveredCardId: String?) -> HoverPullVector {
        var vector = HoverPullVector()
        guard let hoveredCardId else { return vector }
        for (idx, card) in cards.enumerated() where idx < 5 {
            if card.id == hoveredCardId {
                vector[idx] = 1.0
            }
        }
        return vector
    }
}

// MARK: - Unified Animatable Optical Canvas

struct ProfileCardPose {
    let card: FolderProfileCardItem
    let slotIndex: Int
    let depthFromFront: Int
    let pivotX: CGFloat
    let pivotY: CGFloat
    let angleRad: CGFloat
    let skewX: CGFloat
    let scaleX: CGFloat
    let scaleY: CGFloat
    let liftY: CGFloat
    let bend: CGFloat
    let opacity: Double
    let hoverPull: CGFloat
}

struct HeroFrostedFolderCanvas: View, Animatable {
    let folderWidth: CGFloat
    let folderHeight: CGFloat
    let sideOverflow: CGFloat
    let topHeadroom: CGFloat
    let bottomShadowPad: CGFloat
    let palette: ThemePalette
    let frontTone: ProfileCardTone
    let cards: [FolderProfileCardItem]
    let draggedCardId: String?
    let poppedCardId: String?
    let dragPullOffset: CGSize
    var fanProgress: CGFloat
    var hoverPulls: HoverPullVector

    var animatableData: AnimatablePair<CGFloat, HoverPullVector> {
        get { AnimatablePair(fanProgress, hoverPulls) }
        set {
            fanProgress = newValue.first
            hoverPulls = newValue.second
        }
    }

    private var canvasWidth: CGFloat { folderWidth + sideOverflow * 2 }
    private var canvasHeight: CGFloat { topHeadroom + folderHeight + bottomShadowPad }
    private var folderRect: CGRect {
        CGRect(x: sideOverflow, y: topHeadroom, width: folderWidth, height: folderHeight)
    }

    static func sheetSize(for fRect: CGRect) -> CGSize {
        CGSize(width: (fRect.width * 0.81).rounded(), height: (fRect.height * 0.78).rounded())
    }

    var body: some View {
        let fRect = folderRect
        let isDark = palette.isDark
        let isOLED = palette.mode == .oled

        Canvas { rawCtx, _ in
            let sheetSize = Self.sheetSize(for: fRect)
            let poses = Self.computePoses(
                cards: cards,
                in: fRect,
                fanProgress: fanProgress,
                hoverPulls: hoverPulls,
                draggedCardId: draggedCardId,
                poppedCardId: poppedCardId,
                dragPullOffset: dragPullOffset
            )

            // --- LAYER 1: Back Folder Plate + Multi-Layer Shadows + Subtle Tab Sheen ---
            let backPath = buildBackPlatePath(in: fRect)
            rawCtx.drawLayer { shadowCtx in
                shadowCtx.addFilter(
                    .shadow(
                        color: frontTone.accent.opacity(isDark ? 0.24 : 0.13),
                        radius: 28,
                        x: 0,
                        y: 16
                    )
                )
                shadowCtx.addFilter(
                    .shadow(
                        color: isDark ? Color.black.opacity(0.62) : Color(hex: "#1C2038").opacity(0.115),
                        radius: 18,
                        x: 0,
                        y: 10
                    )
                )
                shadowCtx.addFilter(
                    .shadow(
                        color: isDark ? Color.black.opacity(0.36) : Color(hex: "#1C2038").opacity(0.055),
                        radius: 5,
                        x: 0,
                        y: 3
                    )
                )
                shadowCtx.fill(backPath, with: .color(frontTone.backPlateBottom))
            }

            rawCtx.drawLayer { backCtx in
                backCtx.clip(to: backPath)
                backCtx.fill(
                    backPath,
                    with: .linearGradient(
                        Gradient(colors: [frontTone.backPlateTop, frontTone.backPlateBottom]),
                        startPoint: CGPoint(x: fRect.minX, y: fRect.minY),
                        endPoint: CGPoint(x: fRect.maxX, y: fRect.maxY)
                    )
                )
                backCtx.fill(
                    backPath,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(isDark ? 0.22 : 0.54), location: 0.0),
                            .init(color: Color.white.opacity(isDark ? 0.06 : 0.16), location: 0.26),
                            .init(color: Color.clear, location: 0.52)
                        ]),
                        startPoint: CGPoint(x: fRect.minX, y: fRect.minY),
                        endPoint: CGPoint(x: fRect.maxX * 0.72, y: fRect.midY)
                    )
                )
                backCtx.fill(
                    backPath,
                    with: .linearGradient(
                        Gradient(colors: [Color.clear, Color.black.opacity(isDark ? 0.34 : 0.05)]),
                        startPoint: CGPoint(x: fRect.midX, y: fRect.minY),
                        endPoint: CGPoint(x: fRect.midX, y: fRect.maxY)
                    )
                )
            }

            rawCtx.stroke(
                backPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.white.opacity(isDark ? 0.46 : 0.88), location: 0.0),
                        .init(color: Color.white.opacity(isDark ? 0.12 : 0.32), location: 0.40),
                        .init(color: Color.clear, location: 0.78)
                    ]),
                    startPoint: CGPoint(x: fRect.minX, y: fRect.minY),
                    endPoint: CGPoint(x: fRect.maxX, y: fRect.maxY)
                ),
                lineWidth: 1.0
            )

            // --- LAYER 2: Crisp Exposed Real Profile Cards (Clipped ONLY at folder bottom) ---
            rawCtx.drawLayer { cardLayer in
                var bottomClip = Path()
                bottomClip.addRect(CGRect(x: 0, y: 0, width: canvasWidth, height: fRect.maxY - 24))
                bottomClip.addRoundedRect(
                    in: CGRect(x: fRect.minX, y: fRect.maxY - 48, width: fRect.width, height: 48),
                    cornerSize: CGSize(width: 24, height: 24)
                )
                cardLayer.clip(to: bottomClip)
                drawProfileCards(in: &cardLayer, poses: poses, sheetSize: sheetSize, fRect: fRect, drawText: true)
            }

            // --- LAYER 3: True Partitioned Zoned Frosted Glass Pocket ---
            let pocketPath = buildFrontPocketPath(in: fRect)
            rawCtx.drawLayer { pocketCtx in
                pocketCtx.clip(to: pocketPath)

                pocketCtx.fill(
                    Path(fRect),
                    with: .color(frontTone.backPlateBottom.opacity(isDark ? 0.70 : 0.56))
                )

                // ZONE A — Pocket Body ("袋身用大半径模糊，隔着袋身只能看见一团柔和颜色")
                pocketCtx.drawLayer { bodyBlurCtx in
                    bodyBlurCtx.addFilter(.saturation(isDark ? 1.38 : 1.28))
                    bodyBlurCtx.addFilter(.blur(radius: 28))
                    drawProfileCards(in: &bodyBlurCtx, poses: poses, sheetSize: sheetSize, fRect: fRect, drawText: false)
                }

                let topVeil = isDark
                    ? Color(hex: "#1C1A24").opacity(0.36)
                    : Color.white.opacity(0.40)
                let midVeil = isDark
                    ? (isOLED ? Color(hex: "#0D0D12").opacity(0.68) : Color(hex: "#161620").opacity(0.66))
                    : Color.white.opacity(0.68)
                let bottomVeil = isDark
                    ? (isOLED ? Color(hex: "#09090D").opacity(0.88) : Color(hex: "#12121A").opacity(0.86))
                    : Color(hex: "#FBFAFD").opacity(0.88)

                pocketCtx.fill(
                    Path(fRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: topVeil, location: 0.0),
                            .init(color: midVeil, location: 0.44),
                            .init(color: bottomVeil, location: 1.0)
                        ]),
                        startPoint: CGPoint(x: fRect.midX, y: fRect.minY + fRect.height * 0.30),
                        endPoint: CGPoint(x: fRect.midX, y: fRect.maxY)
                    )
                )

                // ZONE B — Pocket Mouth / Lip Contour Band ("袋口轻微模糊，靠近袋口还能辨出轮廓")
                let lipBandPath = buildPocketLipBandPath(in: fRect, bandDepth: 34)
                pocketCtx.drawLayer { lipZoneCtx in
                    lipZoneCtx.drawLayer { mildBlurCtx in
                        mildBlurCtx.addFilter(.saturation(1.14))
                        mildBlurCtx.addFilter(.blur(radius: 4.5))
                        drawProfileCards(in: &mildBlurCtx, poses: poses, sheetSize: sheetSize, fRect: fRect, drawText: false)
                    }
                    lipZoneCtx.fill(
                        Path(fRect),
                        with: .color(isDark ? Color(hex: "#191722").opacity(0.24) : Color.white.opacity(0.25))
                    )
                    lipZoneCtx.drawLayer { maskCtx in
                        maskCtx.blendMode = .destinationIn
                        maskCtx.addFilter(.blur(radius: 11))
                        maskCtx.fill(lipBandPath, with: .color(.white))
                    }
                }

                pocketCtx.fill(
                    Path(fRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(isDark ? 0.11 : 0.36), location: 0.0),
                            .init(color: Color.clear, location: 0.42),
                            .init(color: Color.black.opacity(isDark ? 0.18 : 0.025), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: fRect.midX, y: fRect.minY + fRect.height * 0.30),
                        endPoint: CGPoint(x: fRect.midX, y: fRect.maxY)
                    )
                )
            }

            // Crisp 1.3px Directional Specular Rim Highlight
            rawCtx.stroke(
                pocketPath,
                with: .linearGradient(
                    Gradient(stops: isDark
                        ? [
                            .init(color: Color.white.opacity(0.76), location: 0.0),
                            .init(color: Color.white.opacity(0.36), location: 0.38),
                            .init(color: Color.white.opacity(0.16), location: 0.72),
                            .init(color: Color.white.opacity(0.30), location: 1.0)
                        ]
                        : [
                            .init(color: Color.white.opacity(0.98), location: 0.0),
                            .init(color: Color.white.opacity(0.86), location: 0.36),
                            .init(color: Color.white.opacity(0.60), location: 0.72),
                            .init(color: Color.white.opacity(0.90), location: 1.0)
                        ]),
                    startPoint: CGPoint(x: fRect.midX, y: fRect.minY + fRect.height * 0.30),
                    endPoint: CGPoint(x: fRect.midX, y: fRect.maxY)
                ),
                lineWidth: 1.3
            )

            rawCtx.stroke(
                pocketPath,
                with: .color(isDark ? Color.white.opacity(0.08) : Color(hex: "#0F172A").opacity(0.07)),
                lineWidth: 0.6
            )
        }
        .frame(width: canvasWidth, height: canvasHeight)
    }

    // MARK: - Pose Computation (Level Crisp Resting Stack <-> Elastic Fan + Per-Card Hover Draw)

    static func computePoses(
        cards: [FolderProfileCardItem],
        in fRect: CGRect,
        fanProgress: CGFloat,
        hoverPulls: HoverPullVector,
        draggedCardId: String?,
        poppedCardId: String?,
        dragPullOffset: CGSize
    ) -> [ProfileCardPose] {
        let count = cards.count
        guard count > 0 else { return [] }
        let fp = min(1.08, max(0, fanProgress))
        let basePivotY = fRect.maxY - 24

        return cards.enumerated().map { slotIdx, card in
            let depth = (count - 1) - slotIdx
            let pull = max(0, hoverPulls[slotIdx])
            let isDragged = (draggedCardId == card.id)
            let isPopped = (poppedCardId == card.id)

            // Smooth neighbor parting ("让位感") when an adjacent card is hovered/drawn
            var leftNudgeWeight: CGFloat = 0
            var rightNudgeWeight: CGFloat = 0
            for otherIdx in 0..<min(count, 5) where otherIdx != slotIdx {
                let otherPull = max(0, hoverPulls[otherIdx])
                if otherIdx > slotIdx {
                    leftNudgeWeight += otherPull
                } else {
                    rightNudgeWeight += otherPull
                }
            }
            let netPartDir = rightNudgeWeight - leftNudgeWeight
            let totalNeighborPull = min(1.0, leftNudgeWeight + rightNudgeWeight)

            // Resting stack: strictly level (0 deg) with generous vertical steps
            let restScale = max(0.84, 1.0 - CGFloat(depth) * 0.045)
            let restStepY: CGFloat = count <= 2 ? 36 : (count == 3 ? 31 : 25)
            let restLiftY = -CGFloat(depth) * restStepY

            // Fanned spread: bottom anchored inside pocket, upper corners fan out elastically
            let fanAngleDeg: CGFloat
            let fanShiftX: CGFloat
            let fanLiftY: CGFloat
            let fanSkewX: CGFloat
            if count == 1 {
                fanAngleDeg = 0
                fanShiftX = 0
                fanLiftY = -12
                fanSkewX = 0
            } else if count == 2 {
                fanAngleDeg = slotIdx == 0 ? -9.0 : 5.5
                fanShiftX = slotIdx == 0 ? -fRect.width * 0.115 : fRect.width * 0.060
                fanLiftY = slotIdx == 0 ? -46 : -14
                fanSkewX = slotIdx == 0 ? -0.036 : 0.026
            } else {
                let frac = CGFloat(slotIdx) / CGFloat(count - 1)
                fanAngleDeg = -13.5 + frac * 21.5
                fanShiftX = (-0.152 + frac * 0.252) * fRect.width
                let archLift = -60.0 + (1.0 - abs(frac - 0.35)) * -6.0
                fanLiftY = slotIdx == count - 1 ? -10.0 : archLift + CGFloat(slotIdx) * 3.0
                fanSkewX = (-0.045 + frac * 0.078)
            }

            let partShiftX = netPartDir * 6.0 * (0.35 + 0.65 * fp)
            let partAngleDeg = netPartDir * 1.5 * fp
            let partDipY = totalNeighborPull * 5.0

            let angleDeg = fanAngleDeg * fp + partAngleDeg
            let shiftX = fanShiftX * fp + partShiftX
            let baseLiftY = restLiftY + (fanLiftY - restLiftY) * fp + partDipY
            let skew = fanSkewX * fp
            let baseBend = (count > 1 ? 2.4 : 1.4) * fp

            // Tactile "选卡 / 被抽取" slide outward strictly along this card's own tilted axis!
            let hoverDrawY: CGFloat = (depth == 0 ? -28.0 : -40.0) * pull
            let hoverExtraBend: CGFloat = 3.4 * pull

            let dragX: CGFloat = isDragged ? dragPullOffset.width : 0
            let dragY: CGFloat = isDragged ? dragPullOffset.height : 0
            let dragAngleDeg: CGFloat = isDragged ? (dragPullOffset.width * 0.10) : 0
            let dragBend: CGFloat = isDragged ? min(3.6, abs(dragPullOffset.height) * 0.07) : 0
            let poppedLift: CGFloat = isPopped ? -54 : 0

            let scaleX = restScale + (0.985 - restScale) * fp + 0.032 * pull
            let scaleY = 1.0 + 0.032 * pull

            let pivotX = fRect.midX + shiftX + dragX

            return ProfileCardPose(
                card: card,
                slotIndex: slotIdx,
                depthFromFront: depth,
                pivotX: pivotX,
                pivotY: basePivotY,
                angleRad: (angleDeg + dragAngleDeg) * .pi / 180.0,
                skewX: skew,
                scaleX: scaleX,
                scaleY: scaleY,
                liftY: baseLiftY + hoverDrawY + dragY + poppedLift,
                bend: baseBend + hoverExtraBend + dragBend,
                opacity: isPopped ? 0.18 : 1.0,
                hoverPull: pull
            )
        }
    }

    // MARK: - Pixel-Accurate Forward & Inverse Card Transform + Hit-Testing

    static func forwardTransformPoint(
        _ localPt: CGPoint,
        for pose: ProfileCardPose,
        sheetSize: CGSize,
        in fRect: CGRect
    ) -> CGPoint {
        let restingTopDelta = -(fRect.height * 0.855 - 24)
        let x1 = localPt.x - sheetSize.width * 0.5
        let y1 = localPt.y + restingTopDelta + pose.liftY
        let x2 = x1 * pose.scaleX
        let y2 = y1 * pose.scaleY
        let x3 = x2 + pose.skewX * y2
        let y3 = y2
        let cosA = cos(pose.angleRad)
        let sinA = sin(pose.angleRad)
        let x4 = x3 * cosA - y3 * sinA
        let y4 = x3 * sinA + y3 * cosA
        return CGPoint(x: x4 + pose.pivotX, y: y4 + pose.pivotY)
    }

    static func inverseTransformPoint(
        _ canvasPt: CGPoint,
        for pose: ProfileCardPose,
        sheetSize: CGSize,
        in fRect: CGRect
    ) -> CGPoint {
        let restingTopDelta = -(fRect.height * 0.855 - 24)
        let dx = canvasPt.x - pose.pivotX
        let dy = canvasPt.y - pose.pivotY
        let cosA = cos(pose.angleRad)
        let sinA = sin(pose.angleRad)
        let x3 = dx * cosA + dy * sinA
        let y3 = -dx * sinA + dy * cosA
        let x2 = x3 - pose.skewX * y3
        let y2 = y3
        let safeSX = abs(pose.scaleX) > 1e-4 ? pose.scaleX : 1.0
        let safeSY = abs(pose.scaleY) > 1e-4 ? pose.scaleY : 1.0
        let x1 = x2 / safeSX
        let y1 = y2 / safeSY
        return CGPoint(
            x: x1 + sheetSize.width * 0.5,
            y: y1 - (restingTopDelta + pose.liftY)
        )
    }

    static func hitTestCard(
        at canvasPt: CGPoint,
        cards: [FolderProfileCardItem],
        in fRect: CGRect,
        fanProgress: CGFloat,
        hoverPulls: HoverPullVector,
        draggedCardId: String? = nil,
        poppedCardId: String? = nil,
        dragPullOffset: CGSize = .zero
    ) -> FolderProfileCardItem? {
        guard !cards.isEmpty else { return nil }
        // Points on the front frosted pocket or below the folder never hit cards behind the glass
        if canvasPt.y > fRect.maxY || buildFrontPocketPath(in: fRect).contains(canvasPt) {
            return nil
        }

        let sheetSize = Self.sheetSize(for: fRect)
        let poses = computePoses(
            cards: cards,
            in: fRect,
            fanProgress: fanProgress,
            hoverPulls: hoverPulls,
            draggedCardId: draggedCardId,
            poppedCardId: poppedCardId,
            dragPullOffset: dragPullOffset
        )

        // Check front-to-back so overlapping cards resolve pixel-accurately to the topmost visible card
        for pose in poses.reversed() {
            let localPt = inverseTransformPoint(canvasPt, for: pose, sheetSize: sheetSize, in: fRect)
            if localPt.x < -2 || localPt.x > sheetSize.width + 2
                || localPt.y < -pose.bend - 2 || localPt.y > sheetSize.height + 2 {
                continue
            }
            let paperPath = buildElasticPaperPath(size: sheetSize, cornerRadius: 16, bend: pose.bend)
            if paperPath.contains(localPt) {
                return pose.card
            }
        }
        return nil
    }

    // MARK: - Clean Profile Card Drawing (Zero Shoulder Grazing, Crisp Draw Feedback)

    private func drawProfileCards(
        in ctx: inout GraphicsContext,
        poses: [ProfileCardPose],
        sheetSize: CGSize,
        fRect: CGRect,
        drawText: Bool
    ) {
        let w = sheetSize.width
        let h = sheetSize.height
        let restingTopDelta = -(fRect.height * 0.855 - 24)

        for pose in poses {
            let c = pose.card
            let t = c.tone
            let pull = min(1.0, max(0.0, pose.hoverPull))
            let paperPath = buildElasticPaperPath(size: sheetSize, cornerRadius: 16, bend: pose.bend)

            ctx.drawLayer { cardCtx in
                cardCtx.opacity = pose.opacity
                cardCtx.translateBy(x: pose.pivotX, y: pose.pivotY)
                cardCtx.rotate(by: Angle(radians: Double(pose.angleRad)))
                var skewT = CGAffineTransform.identity
                skewT.c = pose.skewX
                cardCtx.concatenate(skewT)
                cardCtx.scaleBy(x: pose.scaleX, y: pose.scaleY)
                cardCtx.translateBy(x: -w * 0.5, y: restingTopDelta + pose.liftY)

                if drawText {
                    cardCtx.drawLayer { shCtx in
                        shCtx.addFilter(
                            .shadow(
                                color: Color.black.opacity(0.18 + 0.16 * Double(pull)),
                                radius: 7 + 9 * pull,
                                x: 0,
                                y: 3 + 5 * pull
                            )
                        )
                        shCtx.fill(paperPath, with: .color(t.surfaceTop))
                    }
                }

                cardCtx.drawLayer { innerCtx in
                    innerCtx.clip(to: paperPath)

                    innerCtx.fill(
                        paperPath,
                        with: .linearGradient(
                            Gradient(colors: [t.surfaceTop, t.surfaceBottom]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: h)
                        )
                    )

                    // Calm soft luminous lower-right depth bloom for clean frosted pocket diffusion
                    let softBloom = CGRect(x: w * 0.26, y: h * 0.34, width: w * 0.86, height: h * 0.82)
                    innerCtx.fill(
                        Path(ellipseIn: softBloom),
                        with: .radialGradient(
                            Gradient(colors: [t.glowAccent.opacity(0.62 + 0.14 * Double(pull)), Color.clear]),
                            center: CGPoint(x: w * 0.72, y: h * 0.72),
                            startRadius: 8,
                            endRadius: w * 0.48
                        )
                    )

                    innerCtx.fill(
                        Path(CGRect(origin: .zero, size: sheetSize)),
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(
                                    color: Color.white.opacity((pose.bend > 0.2 ? 0.18 : 0.11) + 0.12 * Double(pull)),
                                    location: 0.0
                                ),
                                .init(color: Color.clear, location: 0.44),
                                .init(color: Color.black.opacity(0.10), location: 1.0)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: h)
                        )
                    )

                    if drawText {
                        // Top Row (y = 17pt): Active dot + Profile Name (Left) & Quota/Type Tag (Right)
                        var titleStartX: CGFloat = 17
                        if c.isActive {
                            let dotRect = CGRect(x: 17, y: 13.5, width: 7, height: 7)
                            innerCtx.fill(Path(ellipseIn: dotRect), with: .color(Color(hex: "#39E568")))
                            titleStartX = 30
                        }

                        let titleText = Text(c.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        innerCtx.draw(
                            innerCtx.resolve(titleText),
                            at: CGPoint(x: titleStartX, y: 17),
                            anchor: .leading
                        )

                        let rightTagText = Text(c.rightTag)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.88))
                        innerCtx.draw(
                            innerCtx.resolve(rightTagText),
                            at: CGPoint(x: w - 17, y: 17),
                            anchor: .trailing
                        )

                        // Second Row & Slim Progress Bar on Front Card:
                        // Kept cleanly on the LEFT half above the lower-left pocket cutout
                        if pose.depthFromFront == 0 {
                            let subText = Text(c.leftSubline)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.84))
                            innerCtx.draw(
                                innerCtx.resolve(subText),
                                at: CGPoint(x: 17, y: 42),
                                anchor: .leading
                            )

                            if let frac = c.progressFraction {
                                let barW = w * 0.44
                                let barY: CGFloat = 58
                                let trackRect = CGRect(x: 17, y: barY, width: barW, height: 4)
                                innerCtx.fill(
                                    Path(roundedRect: trackRect, cornerRadius: 2),
                                    with: .color(Color.white.opacity(0.24))
                                )
                                let fillW = max(6, barW * CGFloat(min(1, max(0, frac))))
                                let fillRect = CGRect(x: 17, y: barY, width: fillW, height: 4)
                                innerCtx.fill(
                                    Path(roundedRect: fillRect, cornerRadius: 2),
                                    with: .color(Color.white.opacity(0.92))
                                )
                            }
                        }
                    }
                }

                // Crisp Rim Highlight — brightens cleanly when card is hovered/drawn
                cardCtx.stroke(
                    paperPath,
                    with: .color(Color.white.opacity(0.30 + 0.54 * Double(pull))),
                    lineWidth: 0.95 + 0.65 * pull
                )
            }
        }
    }
}

// MARK: - Interactive Hero Frosted Folder Component (Unified Exact Hit-Testing)

struct HeroFrostedFolderView: View {
    let folderTitle: String
    let folderSubtitle: String
    let frontTone: ProfileCardTone
    let hasActiveProfile: Bool
    let isUpdating: Bool
    let isFanPinned: Bool
    let poppedCardId: String?
    var initialHoveredCardId: String? = nil
    let folderWidth: CGFloat
    let folderHeight: CGFloat
    let sideOverflow: CGFloat
    let topHeadroom: CGFloat
    let bottomShadowPad: CGFloat
    let palette: ThemePalette
    let cards: [FolderProfileCardItem]
    let onInteractCard: (FolderProfileCardItem) -> Void
    let onPullOutCard: (FolderProfileCardItem) -> Void
    let onToggleFan: () -> Void
    let onTapAddSquircle: () -> Void

    @State private var isHoveringFolder: Bool = false
    @State private var hoveredCardId: String? = nil
    @State private var hasPointerMoved: Bool = false
    @State private var draggedCardId: String? = nil
    @State private var dragPullOffset: CGSize = .zero
    @State private var isHoveringAddBtn: Bool = false
    @State private var isShowingHandCursor: Bool = false
    @State private var lastPointerLocation: CGPoint? = nil

    private var effectiveHoveredCardId: String? {
        hasPointerMoved ? hoveredCardId : (hoveredCardId ?? initialHoveredCardId)
    }

    private var canvasWidth: CGFloat { folderWidth + sideOverflow * 2 }
    private var canvasHeight: CGFloat { topHeadroom + folderHeight + bottomShadowPad }
    private var folderRect: CGRect {
        CGRect(x: sideOverflow, y: topHeadroom, width: folderWidth, height: folderHeight)
    }
    private var isFanned: Bool {
        (isHoveringFolder || isHoveringAddBtn || isFanPinned) && cards.count > 1
    }

    private func targetHoverPulls(for hoveredId: String?) -> HoverPullVector {
        HoverPullVector.target(cards: cards, hoveredCardId: hoveredId)
    }

    private func hitCard(at pt: CGPoint, assumeFanned: Bool, hoveredId: String?) -> FolderProfileCardItem? {
        HeroFrostedFolderCanvas.hitTestCard(
            at: pt,
            cards: cards,
            in: folderRect,
            fanProgress: assumeFanned ? 1.0 : 0.0,
            hoverPulls: targetHoverPulls(for: hoveredId),
            draggedCardId: draggedCardId,
            poppedCardId: poppedCardId,
            dragPullOffset: dragPullOffset
        )
    }

    private func updateCursor(hand: Bool) {
        guard hand != isShowingHandCursor else { return }
        isShowingHandCursor = hand
        if hand {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    private func updateHover(at pt: CGPoint) {
        hasPointerMoved = true
        lastPointerLocation = pt
        let fRect = folderRect
        let pocketContains = buildFrontPocketPath(in: fRect).contains(pt)
        let backContains = buildBackPlatePath(in: fRect).contains(pt)

        // When resting, require entering actual folder or resting cards to wake fan;
        // once fanned, keep fan rock-steady inside the generous fanned card envelope
        let nextHoveringFolder: Bool
        if isHoveringFolder {
            let fannedEnvelope = CGRect(
                x: max(0, fRect.minX - sideOverflow * 0.90),
                y: max(0, fRect.minY - topHeadroom * 0.92),
                width: min(canvasWidth, fRect.width + sideOverflow * 1.80),
                height: fRect.height + topHeadroom * 0.92
            )
            let hitWhileFanned = hitCard(
                at: pt,
                assumeFanned: cards.count > 1,
                hoveredId: hoveredCardId
            )
            nextHoveringFolder = (hitWhileFanned != nil || pocketContains || backContains || fannedEnvelope.contains(pt))
        } else {
            let hitResting = hitCard(
                at: pt,
                assumeFanned: isFanPinned && cards.count > 1,
                hoveredId: hoveredCardId
            )
            nextHoveringFolder = (hitResting != nil || pocketContains || backContains)
        }

        let effectiveFanned = (nextHoveringFolder || isHoveringAddBtn || isFanPinned) && cards.count > 1
        let nextCard = hitCard(
            at: pt,
            assumeFanned: effectiveFanned,
            hoveredId: hoveredCardId
        )

        if nextHoveringFolder != isHoveringFolder {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                isHoveringFolder = nextHoveringFolder
            }
        }
        if nextCard?.id != hoveredCardId {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.76)) {
                hoveredCardId = nextCard?.id
            }
        }
        updateCursor(hand: nextCard != nil || pocketContains)
    }

    var body: some View {
        let fRect = folderRect
        let activeHoverId = effectiveHoveredCardId
        let pulls = targetHoverPulls(for: activeHoverId)

        ZStack(alignment: .topLeading) {
            HeroFrostedFolderCanvas(
                folderWidth: folderWidth,
                folderHeight: folderHeight,
                sideOverflow: sideOverflow,
                topHeadroom: topHeadroom,
                bottomShadowPad: bottomShadowPad,
                palette: palette,
                frontTone: frontTone,
                cards: cards,
                draggedCardId: draggedCardId,
                poppedCardId: poppedCardId,
                dragPullOffset: dragPullOffset,
                fanProgress: isFanned ? 1.0 : 0.0,
                hoverPulls: pulls
            )
            .allowsHitTesting(false)

            // Unified pixel-accurate hover, click, double-click & drag surface across entire canvas
            Color.clear
                .contentShape(Rectangle())
                .frame(width: canvasWidth, height: canvasHeight)
                .onContinuousHover(coordinateSpace: .local) { phase in
                    switch phase {
                    case .active(let pt):
                        updateHover(at: pt)
                    case .ended:
                        lastPointerLocation = nil
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
                            isHoveringFolder = false
                            hoveredCardId = nil
                        }
                        updateCursor(hand: false)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            let dist = hypot(value.translation.width, value.translation.height)
                            if dist >= 9 {
                                if draggedCardId == nil {
                                    if let startHit = hitCard(
                                        at: value.startLocation,
                                        assumeFanned: isFanned,
                                        hoveredId: hoveredCardId
                                    ) {
                                        draggedCardId = startHit.id
                                        hoveredCardId = startHit.id
                                    }
                                }
                                if draggedCardId != nil {
                                    dragPullOffset = CGSize(
                                        width: max(-52, min(52, value.translation.width * 0.45)),
                                        height: max(-58, min(22, value.translation.height * 0.55))
                                    )
                                }
                            }
                        }
                        .onEnded { value in
                            let dist = hypot(value.translation.width, value.translation.height)
                            if let activeDragId = draggedCardId {
                                let pulledUp = value.translation.height < -26
                                let draggedCard = cards.first(where: { $0.id == activeDragId })
                                withAnimation(.spring(response: 0.40, dampingFraction: 0.76)) {
                                    dragPullOffset = .zero
                                    draggedCardId = nil
                                }
                                if pulledUp, let draggedCard {
                                    onPullOutCard(draggedCard)
                                }
                            } else if dist < 9 {
                                // Clean Click (Single or Double) — pixel-exact card hit-test!
                                if let hit = hitCard(
                                    at: value.location,
                                    assumeFanned: isFanned,
                                    hoveredId: hoveredCardId
                                ) ?? hitCard(
                                    at: value.startLocation,
                                    assumeFanned: isFanned,
                                    hoveredId: hoveredCardId
                                ) {
                                    onInteractCard(hit)
                                } else if buildFrontPocketPath(in: fRect).contains(value.location) {
                                    onToggleFan()
                                }
                            }
                        }
                )
                .zIndex(10)

            // Non-interactive pocket visual labels (badge, title, subtitle)
            pocketForegroundLabels
                .frame(width: folderWidth, height: folderHeight)
                .offset(x: sideOverflow, y: topHeadroom)
                .allowsHitTesting(false)
                .zIndex(20)

            // Interactive '+' squircle button ONLY in its exact 40x40 bottom-right area
            addSquircleButton
                .offset(
                    x: sideOverflow + folderWidth - 24 - 40,
                    y: topHeadroom + folderHeight - 20 - 40
                )
                .zIndex(30)
        }
        .frame(width: canvasWidth, height: canvasHeight)
        .animation(.spring(response: 0.44, dampingFraction: 0.78), value: isFanned)
        .animation(.spring(response: 0.44, dampingFraction: 0.78), value: cards.last?.id)
        .animation(.spring(response: 0.40, dampingFraction: 0.80), value: poppedCardId)
        .onChange(of: cards.last?.id) { _, _ in
            if let pt = lastPointerLocation {
                updateHover(at: pt)
            }
        }
        .onAppear {
            if let initHover = initialHoveredCardId {
                hoveredCardId = initHover
            }
        }
        .onDisappear {
            updateCursor(hand: false)
        }
    }

    private var pocketForegroundLabels: some View {
        VStack {
            // Raised Right Shoulder: Clean High-Contrast Active Pill
            HStack {
                Spacer()
                if hasActiveProfile {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: "#28C840"))
                            .frame(width: 6, height: 6)
                            .shadow(color: Color(hex: "#28C840").opacity(0.65), radius: 4)
                        Text("使用中")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(
                                palette.isDark
                                    ? Color.white.opacity(0.95)
                                    : Color(hex: "#18181D").opacity(0.88)
                            )
                    }
                    .padding(.horizontal, 10.5)
                    .padding(.vertical, 4.5)
                    .background(
                        Capsule()
                            .fill(palette.isDark ? Color(hex: "#0D0E14").opacity(0.48) : Color.white.opacity(0.84))
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(palette.isDark ? 0.26 : 0.94), lineWidth: 0.8)
                            )
                    )
                }
            }
            .padding(.top, folderHeight * 0.365)
            .padding(.trailing, 18)

            Spacer()

            // Bottom Row: Folder Collection Title + Slash Subtitle (Left)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4.5) {
                    Text(folderTitle)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(palette.isDark ? Color(hex: "#F6F7FA") : Color(hex: "#1C1C20"))
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if isUpdating {
                            PocketEqualizerBars(color: frontTone.accent)
                        }
                        Text(folderSubtitle)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .tracking(0.55)
                            .foregroundStyle(
                                palette.isDark
                                    ? Color.white.opacity(0.68)
                                    : Color(hex: "#3C3E4A").opacity(0.72)
                            )
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 56)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }

    private var addSquircleButton: some View {
        let sqShape = RoundedRectangle(cornerRadius: 11.5, style: .continuous)
        return Button(action: onTapAddSquircle) {
            ZStack {
                sqShape.fill(
                    LinearGradient(
                        colors: palette.isDark
                            ? [Color(hex: "#343646"), Color(hex: "#1C1D26")]
                            : [Color(hex: "#2B2B32"), Color(hex: "#17171B")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                sqShape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.36), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
                Image(systemName: "plus")
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 40, height: 40)
            .shadow(
                color: Color.black.opacity(palette.isDark ? 0.54 : 0.25),
                radius: isHoveringAddBtn ? 10 : 6.5,
                y: isHoveringAddBtn ? 4.5 : 3
            )
            .scaleEffect(isHoveringAddBtn ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(.spring(response: 0.24, dampingFraction: 0.75)) {
                isHoveringAddBtn = inside
            }
            if inside {
                NSCursor.pointingHand.set()
            } else if !isShowingHandCursor {
                NSCursor.arrow.set()
            }
        }
    }
}

// MARK: - Live Equalizer Bars for Syncing Status

private struct PocketEqualizerBars: View {
    let color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 1.8) {
                ForEach(0..<4, id: \.self) { idx in
                    let phase = sin(t * 7.5 + Double(idx) * 1.4)
                    let h = 4.0 + CGFloat((phase + 1.0) * 0.5) * 6.5
                    Capsule()
                        .fill(color)
                        .frame(width: 2.2, height: h)
                }
            }
            .frame(height: 11)
        }
    }
}
