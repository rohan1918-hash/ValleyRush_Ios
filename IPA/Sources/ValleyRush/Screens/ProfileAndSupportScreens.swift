import SwiftUI
import UserNotifications

// MARK: - Profile Hub

struct ProfileView: View {
    var embedded: Bool = false
    @EnvironmentObject private var appState: AppState
    @AppStorage("vr_appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    @State private var profile: ProfileModel?
    @State private var notifyOrders = true
    @State private var prefsLoaded = false

    var body: some View {
        if embedded {
            content
        } else {
            NavigationStack {
                content
                    .trackTabBarScroll()
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 18) {
                headerCard

                settingsSection("Activity") {
                    if appState.user != nil {
                        NavigationLink {
                            OrdersListView()
                        } label: {
                            SettingsMenuRow(
                                icon: "shippingbox.fill",
                                title: "My Orders",
                                subtitle: "Track deliveries, returns & invoices"
                            )
                        }
                        .buttonStyle(.plain)

                        settingsDivider

                        NavigationLink {
                            WishlistView()
                        } label: {
                            SettingsMenuRow(
                                icon: "heart.fill",
                                title: "Wishlist",
                                subtitle: appState.wishlist.isEmpty ? "Saved picks for later" : "\(appState.wishlist.count) saved item\(appState.wishlist.count == 1 ? "" : "s")",
                                badge: appState.wishlist.count
                            )
                        }
                        .buttonStyle(.plain)

                        settingsDivider
                    }

                    NavigationLink {
                        AddressListView(selectable: false)
                    } label: {
                        SettingsMenuRow(
                            icon: "mappin.and.ellipse",
                            title: "Saved Addresses",
                            subtitle: appState.addresses.isEmpty ? "Manage delivery locations" : "\(appState.addresses.count) saved address\(appState.addresses.count == 1 ? "" : "es")"
                        )
                    }
                    .buttonStyle(.plain)

                    if appState.user != nil {
                        settingsDivider

                        NavigationLink {
                            NotificationsView()
                        } label: {
                            SettingsMenuRow(
                                icon: "bell.fill",
                                title: "Notifications",
                                subtitle: appState.unreadCount > 0 ? "\(appState.unreadCount) unread alerts" : "Order & deal updates",
                                badge: appState.unreadCount
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                settingsSection("Preferences") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            settingsIconTile("circle.lefthalf.filled")
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Appearance")
                                    .font(Brand.font(14.5, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                Text("Switch between System, Light & Obsidian Dark")
                                    .font(Brand.font(11.5))
                                    .foregroundStyle(Brand.muted)
                            }
                            Spacer()
                        }
                        AppearanceGlassPicker(selectionRaw: $appearanceRaw)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)

                    if appState.user != nil {
                        settingsDivider

                        SettingsToggleRow(
                            icon: "bell.badge.fill",
                            title: "Order & Delivery Alerts",
                            subtitle: "Real-time status & rider updates",
                            isOn: $notifyOrders,
                            disabled: !prefsLoaded
                        ) { val in
                            Task { try? await CommerceService.updatePreferences(["notifyOrders": val]) }
                        }

                        settingsDivider

                        NavigationLink {
                            SettingsView()
                        } label: {
                            SettingsMenuRow(
                                icon: "gearshape.fill",
                                title: "Settings & Privacy",
                                subtitle: "Offers, password & account safety"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                settingsSection("Support & Legal") {
                    if appState.user != nil {
                        NavigationLink {
                            SupportCenterView()
                        } label: {
                            SettingsMenuRow(
                                icon: "headphones",
                                title: "Help & Support",
                                subtitle: "Open tickets & chat with us"
                            )
                        }
                        .buttonStyle(.plain)

                        settingsDivider
                    }

                    NavigationLink {
                        LegalCenterView()
                    } label: {
                        SettingsMenuRow(
                            icon: "doc.text.fill",
                            title: "Legal & Policies",
                            subtitle: "Terms, privacy & refund policy"
                        )
                    }
                    .buttonStyle(.plain)

                    settingsDivider

                    NavigationLink {
                        HelpContactView()
                    } label: {
                        SettingsMenuRow(
                            icon: "building.2.fill",
                            title: "Contact & Company Info",
                            subtitle: "Support desk & grievance officer"
                        )
                    }
                    .buttonStyle(.plain)
                }

                if let role = appState.user?.role.uppercased(), role == "ADMIN" || role == "SELLER" {
                    settingsSection("Workspace") {
                        NavigationLink {
                            AnalyticsView()
                        } label: {
                            SettingsMenuRow(
                                icon: "chart.bar.fill",
                                title: "Business Analytics",
                                subtitle: "Orders, catalog & revenue"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if appState.user != nil {
                    Button {
                        Task { await appState.logout() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14.5, weight: .semibold))
                            Text("Sign out")
                                .font(Brand.font(14.5, weight: .semibold))
                        }
                        .foregroundStyle(Brand.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .liquidGlassCapsule(tint: Brand.dangerBg, tintOpacity: 0.45)
                    }
                    .buttonStyle(SpringPressStyle())
                }

                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.7"
                let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "11"
                VStack(spacing: 3) {
                    Text("Valley Rush · v\(version) (\(build))")
                        .font(Brand.font(11.5))
                        .foregroundStyle(Brand.faint)
                    Text("TeamGodsEye")
                        .font(Brand.font(11, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Brand.actionAccent.opacity(0.85))
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, embedded ? 24 : 88)
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if appState.user != nil {
                if let p = try? await CommerceService.fetchProfile() {
                    profile = p
                    notifyOrders = p.notifyOrders
                }
                prefsLoaded = true
            }
        }
    }

    @ViewBuilder
    private var headerCard: some View {
        if let user = appState.user {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Brand.heroGradient)
                        .frame(width: 56, height: 56)
                        .overlay(
                            Circle()
                                .strokeBorder(Brand.actionAccent.opacity(0.45), lineWidth: 1.2)
                        )
                    Text(initials(user.name))
                        .font(Brand.font(19, weight: .bold))
                        .foregroundStyle(Color(hex: 0xF2BC5E))
                }
                VStack(alignment: .leading, spacing: 2.5) {
                    Text(profile?.name ?? user.name)
                        .font(Brand.font(17, weight: .bold))
                        .foregroundStyle(Brand.ink)
                    Text(profile?.email ?? user.email)
                        .font(Brand.font(12.5))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                    if let phone = profile?.phone, !phone.isEmpty {
                        Text(phone)
                            .font(Brand.font(11.5, weight: .medium))
                            .foregroundStyle(Brand.inkSoft)
                    }
                }
                Spacer(minLength: 4)
                NavigationLink {
                    ProfileEditView(initialProfile: profile) { updated in
                        profile = updated
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Edit")
                            .font(Brand.font(12.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(Brand.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.28, isInteractive: true)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 22)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(Brand.lavenderTile).frame(width: 52, height: 52)
                        Image(systemName: "person.crop.circle.badge.plus")
                            .font(.system(size: 24))
                            .foregroundStyle(Brand.actionAccent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sign in to Valley Rush")
                            .font(Brand.font(16, weight: .bold))
                            .foregroundStyle(Brand.ink)
                        Text("Track orders, save favourites, and check out faster.")
                            .font(Brand.font(12.5))
                            .foregroundStyle(Brand.muted)
                    }
                }
                GradientButton(label: "Sign in or Register") {
                    appState.route = .login
                }
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 22)
        }
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let str = parts.compactMap { $0.first.map(String.init) }.joined()
        return str.isEmpty ? "V" : str.uppercased()
    }
}

private func settingsSection<Content: View>(
    _ title: String,
    @ViewBuilder content: () -> Content
) -> some View {
    VStack(alignment: .leading, spacing: 7) {
        Text(title.uppercased())
            .font(Brand.font(11, weight: .bold))
            .tracking(0.85)
            .foregroundStyle(Brand.muted)
            .padding(.horizontal, 6)

        VStack(spacing: 0) {
            content()
        }
        .padding(.vertical, 4)
        .liquidGlassCard(cornerRadius: 20)
    }
}

private var settingsDivider: some View {
    Rectangle()
        .fill(Brand.line.opacity(0.7))
        .frame(height: 0.75)
        .padding(.leading, 60)
        .padding(.trailing, 14)
}

private func settingsIconTile(_ systemName: String, destructive: Bool = false) -> some View {
    ZStack {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(destructive ? Brand.dangerBg : Brand.lavenderTile)
            .frame(width: 34, height: 34)
        Image(systemName: systemName)
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(destructive ? Brand.danger : Brand.actionAccent)
    }
}

private struct SettingsMenuRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var badge: Int = 0
    var destructive: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            settingsIconTile(icon, destructive: destructive)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(Brand.font(14.5, weight: .semibold))
                    .foregroundStyle(destructive ? Brand.danger : Brand.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Brand.font(11.5))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if badge > 0 {
                Text(badge > 99 ? "99+" : "\(badge)")
                    .font(Brand.font(11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Brand.actionAccent))
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Brand.muted.opacity(0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var disabled: Bool = false
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            settingsIconTile(icon)
            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(Brand.font(14.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Brand.font(11.5))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            LiquidGlassToggle(isOn: $isOn)
                .disabled(disabled)
                .onChange(of: isOn) { _, val in
                    guard !disabled else { return }
                    onToggle(val)
                }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

// MARK: - Edit Profile

struct ProfileEditView: View {
    let initialProfile: ProfileModel?
    let onSaved: (ProfileModel) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @State private var name = ""
    @State private var phone = ""
    @State private var avatarUrl = ""
    @State private var loading = false
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GlassInputField(icon: "person", placeholder: "Your full name", text: $name)
                GlassInputField(icon: "phone", placeholder: "10-digit mobile number", text: $phone, keyboard: .phonePad)
                GlassInputField(icon: "photo", placeholder: "Avatar image URL (optional)", text: $avatarUrl, keyboard: .URL)

                GradientButton(
                    label: "Save Changes",
                    loading: busy,
                    disabled: name.trimmingCharacters(in: .whitespaces).count < 2
                ) {
                    Task { await save() }
                }
                .padding(.top, 8)
            }
            .padding(16)
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let p = initialProfile {
                apply(p)
            } else {
                loading = true
                if let p = try? await CommerceService.fetchProfile() {
                    apply(p)
                } else if let u = appState.user {
                    name = u.name
                }
                loading = false
            }
        }
    }

    private func apply(_ p: ProfileModel) {
        name = p.name
        phone = p.phone ?? ""
        avatarUrl = p.avatarUrl ?? ""
    }

    private func save() async {
        busy = true
        defer { busy = false }
        do {
            let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedAvatar = avatarUrl.trimmingCharacters(in: .whitespacesAndNewlines)
            let updated = try await CommerceService.updateProfile(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                phone: trimmedPhone.isEmpty ? nil : trimmedPhone,
                avatarUrl: trimmedAvatar.isEmpty ? nil : trimmedAvatar
            )
            await appState.refreshProfile()
            appState.showToast("Profile updated")
            onSaved(updated)
            dismiss()
        } catch {
            appState.showToast(apiMessage(error), isError: true)
        }
    }
}

// MARK: - Wishlist

struct WishlistView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if appState.wishlist.isEmpty {
                EmptyStateView(
                    icon: "heart",
                    title: "Your wishlist is empty",
                    message: "Tap the heart on any product to save it here for later.",
                    actionLabel: "Browse store"
                ) {
                    appState.selectedTab = 0
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(appState.wishlist) { item in
                            HStack(spacing: 12) {
                                NavigationLink {
                                    ProductDetailView(productId: item.productId)
                                } label: {
                                    HStack(spacing: 12) {
                                        ProductImageWell(urlString: item.imageUrl, height: 68, placeholderIcon: "heart", cornerRadius: 12)
                                            .frame(width: 68, height: 68)
                                        VStack(alignment: .leading, spacing: 4) {
                                            if let brand = item.brand, !brand.isEmpty {
                                                Text(brand)
                                                    .font(Brand.font(11, weight: .semibold))
                                                    .foregroundStyle(Brand.violet)
                                            }
                                            Text(item.name)
                                                .font(Brand.font(14, weight: .semibold))
                                                .foregroundStyle(Brand.ink)
                                                .lineSpacing(1.5)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            HStack(spacing: 6) {
                                                Text(rupees(item.sellingPrice))
                                                    .font(Brand.font(14, weight: .bold))
                                                    .foregroundStyle(Brand.ink)
                                                if item.mrp > item.sellingPrice {
                                                    Text(rupees(item.mrp))
                                                        .font(Brand.font(12))
                                                        .strikethrough()
                                                        .foregroundStyle(Brand.faint)
                                                }
                                                if !item.inStock {
                                                    StatusPill(label: "Out of stock", fg: Brand.danger, bg: Brand.dangerBg)
                                                }
                                            }
                                        }
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer(minLength: 4)

                                Button {
                                    Task {
                                        do {
                                            try await appState.removeWishlist(productId: item.productId)
                                        } catch {
                                            appState.showToast(apiMessage(error), isError: true)
                                        }
                                    }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 16))
                                        .foregroundStyle(Brand.danger)
                                        .padding(10)
                                }
                            }
                            .padding(12)
                            .liquidGlassCard(cornerRadius: 18)
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 32)
                }
                .refreshable { await appState.refreshWishlist() }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Wishlist")
        .navigationBarTitleDisplayMode(.inline)
        .task { await appState.refreshWishlist() }
    }
}

// MARK: - Notifications

struct NotificationsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var items: [AppNotification] = []
    @State private var loading = true
    @State private var error: Error?
    @State private var navOrderId: Int?

    var body: some View {
        Group {
            if loading && items.isEmpty {
                SimpleListSkeleton(rows: 5)
            } else if let error, items.isEmpty {
                ErrorStateView(error: error, title: "Couldn't load notifications") {
                    Task { await load() }
                }
            } else if items.isEmpty {
                EmptyStateView(
                    icon: "bell",
                    title: "All caught up",
                    message: "Order updates and delivery alerts will appear here."
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(items) { n in
                            Button {
                                Task { await handleTap(n) }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(n.read ? Brand.lavender : Brand.violet)
                                            .frame(width: 10, height: 10)
                                    }
                                    .padding(.top, 6)

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(n.title)
                                                .font(Brand.font(14, weight: n.read ? .semibold : .bold))
                                                .foregroundStyle(Brand.ink)
                                            Spacer()
                                            if let dt = n.createdAt {
                                                Text(dt.formatted(.relative(presentation: .named)))
                                                    .font(Brand.font(11))
                                                    .foregroundStyle(Brand.faint)
                                            }
                                        }
                                        Text(n.body)
                                            .font(Brand.font(12.5))
                                            .foregroundStyle(Brand.muted)
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                                .padding(14)
                                .liquidGlassCard(
                                    cornerRadius: 18,
                                    tint: n.read ? .white : Brand.lavender,
                                    tintOpacity: n.read ? 0.94 : 0.98
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if items.contains(where: { !$0.read }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark all read") {
                        let prevItems = items
                        let prevUnread = appState.unreadCount
                        items = items.map { $0.markedRead }
                        appState.unreadCount = 0
                        Task {
                            do {
                                try await CommerceService.markAllNotificationsRead()
                            } catch {
                                items = prevItems
                                appState.unreadCount = prevUnread
                                appState.showToast(apiMessage(error), isError: true)
                            }
                        }
                    }
                    .font(Brand.font(13, weight: .semibold))
                }
            }
        }
        .task { await load() }
        .navigationDestination(item: $navOrderId) { id in
            OrderDetailView(orderId: id)
        }
    }

    private func load() async {
        loading = items.isEmpty
        error = nil
        do {
            items = try await CommerceService.fetchNotifications()
            appState.unreadCount = items.filter { !$0.read }.count
        } catch {
            self.error = error
        }
        loading = false
    }

    private func handleTap(_ n: AppNotification) async {
        if let refId = n.refId, n.type.uppercased().contains("ORDER") {
            navOrderId = refId
        }
        if !n.read {
            let prevUnread = appState.unreadCount
            if let idx = items.firstIndex(where: { $0.id == n.id }) {
                items[idx] = n.markedRead
            }
            appState.unreadCount = max(0, appState.unreadCount - 1)
            do {
                try await CommerceService.markNotificationRead(id: n.id)
            } catch {
                appState.unreadCount = prevUnread
                await load()
            }
        }
    }
}

// MARK: - Settings, Password & Account Deletion

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var pushManager = PushNotificationManager.shared
    @AppStorage("vr_appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    @State private var notifyOrders = true
    @State private var notifyOffers = true
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                settingsSection("Appearance") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            settingsIconTile("circle.lefthalf.filled")
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Theme")
                                    .font(Brand.font(14.5, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                Text("System, Gallery White or Obsidian Dark")
                                    .font(Brand.font(11.5))
                                    .foregroundStyle(Brand.muted)
                            }
                            Spacer()
                        }
                        AppearanceGlassPicker(selectionRaw: $appearanceRaw)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                settingsSection("Notifications") {
                    pushPermissionRow

                    settingsDivider

                    SettingsToggleRow(
                        icon: "shippingbox.fill",
                        title: "Order & delivery updates",
                        subtitle: "Dispatches, rider arrival & receipts",
                        isOn: $notifyOrders,
                        disabled: !loaded
                    ) { val in
                        Task { try? await CommerceService.updatePreferences(["notifyOrders": val]) }
                    }

                    settingsDivider

                    SettingsToggleRow(
                        icon: "tag.fill",
                        title: "Offers & promotions",
                        subtitle: "Seasonal drops & discount codes",
                        isOn: $notifyOffers,
                        disabled: !loaded
                    ) { val in
                        Task { try? await CommerceService.updatePreferences(["notifyOffers": val]) }
                    }
                }

                settingsSection("Security") {
                    NavigationLink {
                        ChangePasswordView()
                    } label: {
                        SettingsMenuRow(
                            icon: "lock.rotation",
                            title: "Change password",
                            subtitle: "Update your sign-in credentials"
                        )
                    }
                    .buttonStyle(.plain)

                    settingsDivider

                    NavigationLink {
                        DeleteAccountView()
                    } label: {
                        SettingsMenuRow(
                            icon: "trash.fill",
                            title: "Delete account",
                            subtitle: "Permanently remove account data",
                            destructive: true
                        )
                    }
                    .buttonStyle(.plain)
                }

                settingsSection("Policies") {
                    NavigationLink {
                        LegalCenterView()
                    } label: {
                        SettingsMenuRow(
                            icon: "doc.text.fill",
                            title: "Legal & Policies",
                            subtitle: "Terms, privacy & refund rules"
                        )
                    }
                    .buttonStyle(.plain)
                }

                Text("TeamGodsEye")
                    .font(Brand.font(11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Brand.actionAccent.opacity(0.85))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await pushManager.refreshAuthorizationStatus()
            if let p = try? await CommerceService.fetchProfile() {
                notifyOrders = p.notifyOrders
                notifyOffers = p.notifyOffers
            }
            loaded = true
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await pushManager.refreshAuthorizationStatus() }
            }
        }
    }

    @ViewBuilder
    private var pushPermissionRow: some View {
        let status = pushManager.authorizationStatus
        let enabled = status == .authorized || status == .provisional || status == .ephemeral
        let denied = status == .denied
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            pushManager.requestAuthorizationAndRegister(fromUserAction: true)
        } label: {
            HStack(spacing: 12) {
                settingsIconTile(enabled ? "bell.badge.fill" : "bell.slash.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text("iOS Push Alerts")
                        .font(Brand.font(14.5, weight: .semibold))
                        .foregroundStyle(Brand.ink)
                    Text(
                        enabled
                            ? "Live order alerts enabled on this iPhone"
                            : (denied ? "Disabled in iOS Settings · Tap to open" : "Tap to allow push notifications")
                    )
                    .font(Brand.font(11.5))
                    .foregroundStyle(Brand.muted)
                }
                Spacer(minLength: 6)
                Text(enabled ? "Enabled" : (denied ? "Settings" : "Turn On"))
                    .font(Brand.font(11.5, weight: .bold))
                    .foregroundStyle(enabled ? Brand.success : .white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(enabled ? AnyShapeStyle(Brand.successBg) : AnyShapeStyle(Brand.buttonGradient))
                    )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ChangePasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @State private var current = ""
    @State private var next = ""
    @State private var confirm = ""
    @State private var busy = false
    @State private var hasPassword = true

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if hasPassword {
                    GlassInputField(icon: "lock", placeholder: "Current password", text: $current, isSecure: true)
                } else {
                    NoticeBox(icon: "key.fill", text: "Your account uses Google/Apple sign-in. Set an optional password below if you also want to sign in with email.")
                }
                GlassInputField(icon: "lock.rotation", placeholder: "New password (min 8 characters)", text: $next, isSecure: true)
                GlassInputField(icon: "lock.shield", placeholder: "Confirm new password", text: $confirm, isSecure: true)

                GradientButton(
                    label: hasPassword ? "Update Password" : "Set Password",
                    loading: busy,
                    disabled: (hasPassword && current.isEmpty) || next.count < 8 || next != confirm
                ) {
                    Task { await submit() }
                }
                .padding(.top, 6)
            }
            .padding(16)
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle(hasPassword ? "Change Password" : "Set Password")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let profile = try? await CommerceService.fetchProfile() {
                hasPassword = profile.hasPassword
            }
        }
    }

    private func submit() async {
        busy = true
        defer { busy = false }
        do {
            try await CommerceService.changePassword(current: current, next: next)
            appState.showToast("Password updated")
            dismiss()
        } catch {
            appState.showToast(apiMessage(error), isError: true)
        }
    }
}

struct DeleteAccountView: View {
    @EnvironmentObject private var appState: AppState
    @State private var password = ""
    @State private var busy = false
    @State private var hasPassword = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                NoticeBox(
                    icon: "exclamationmark.triangle.fill",
                    fg: Brand.danger,
                    bg: Brand.dangerBg,
                    text: "Deleting your account removes your saved addresses, wishlist, and personal profile data. Past tax invoices may be retained as required by law."
                )

                if hasPassword {
                    GlassInputField(icon: "lock", placeholder: "Enter your password", text: $password, isSecure: true)
                } else {
                    GlassInputField(icon: "trash", placeholder: "Type DELETE to confirm", text: $password, capitalization: .characters)
                }

                GradientButton(
                    label: "Permanently Delete Account",
                    loading: busy,
                    disabled: hasPassword ? password.isEmpty : password.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() != "DELETE",
                    gradient: LinearGradient(colors: [Brand.danger, Color(hex: 0x991B1B)], startPoint: .leading, endPoint: .trailing)
                ) {
                    Task { await deleteAccount() }
                }
            }
            .padding(16)
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle("Delete Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let profile = try? await CommerceService.fetchProfile() {
                hasPassword = profile.hasPassword
            }
        }
    }

    private func deleteAccount() async {
        busy = true
        defer { busy = false }
        do {
            try await CommerceService.deleteAccount(password: password)
            appState.showToast("Account deleted")
            await appState.logout()
        } catch {
            appState.showToast(apiMessage(error), isError: true)
        }
    }
}

// MARK: - Support Center & Live Chat

struct SupportCenterView: View {
    @State private var tickets: [SupportTicketSummary] = []
    @State private var loading = true
    @State private var error: Error?
    @State private var showNewTicket = false
    @State private var createdRoute: CreatedTicketRoute?

    var body: some View {
        Group {
            if loading && tickets.isEmpty {
                SimpleListSkeleton(rows: 4)
            } else if let error, tickets.isEmpty {
                ErrorStateView(error: error, title: "Couldn't load your requests") {
                    Task { await load() }
                }
            } else if tickets.isEmpty {
                EmptyStateView(
                    icon: "headphones",
                    title: "How can we help?",
                    message: "Start a request about an order, a payment, a refund or your account. We usually reply within minutes.",
                    actionLabel: "New request"
                ) {
                    showNewTicket = true
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(tickets) { t in
                            NavigationLink {
                                SupportChatView(ticketId: t.id, subject: t.subject)
                            } label: {
                                ticketCard(t)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 84)
                }
                .refreshable { await load() }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Help & Support")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewTicket = true
                } label: {
                    Label("New", systemImage: "plus.bubble.fill")
                        .font(Brand.font(13.5, weight: .semibold))
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showNewTicket) {
            NewSupportTicketSheet { id, subject in
                createdRoute = CreatedTicketRoute(id: id, subject: subject)
                Task { await load() }
            }
        }
        .navigationDestination(item: $createdRoute) { route in
            SupportChatView(ticketId: route.id, subject: route.subject)
        }
    }

    private func ticketCard(_ t: SupportTicketSummary) -> some View {
        let style: (Color, Color) = switch t.status.uppercased() {
        case "RESOLVED": (Brand.success, Brand.successBg)
        case "IN_PROGRESS": (Brand.warning, Brand.warningBg)
        default: (Brand.info, Brand.infoBg)
        }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(t.subject)
                    .font(Brand.font(14.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                Text([
                    t.orderId.map { "Order #\($0)" },
                    OrderDateHelper.format(t.createdAt),
                ].compactMap { $0 }.joined(separator: " · "))
                .font(Brand.font(12))
                .foregroundStyle(Brand.muted)
            }
            Spacer()
            StatusPill(
                label: t.status.replacingOccurrences(of: "_", with: " ").lowercased(),
                fg: style.0,
                bg: style.1
            )
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18)
    }

    private func load() async {
        loading = tickets.isEmpty
        error = nil
        do {
            tickets = try await CommerceService.myTickets()
        } catch {
            self.error = error
        }
        loading = false
    }
}

private struct CreatedTicketRoute: Identifiable, Hashable {
    let id: Int
    let subject: String
}

private struct NewSupportTicketSheet: View {
    let onCreated: (Int, String) -> Void
    @Environment(\.dismiss) private var dismiss

    private let topics = [
        ("Order issue", "ISSUE"),
        ("Payment or refund", "ISSUE"),
        ("My account", "ISSUE"),
        ("Something else", "ISSUE"),
    ]
    @State private var selectedIndex = 0
    @State private var orderIdText = ""
    @State private var message = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Select a topic")
                    .font(Brand.font(14, weight: .bold))

                FlowTopicChips(topics: topics.map(\.0), selectedIndex: $selectedIndex)

                Text("Returning something? Open the order in My Orders and tap Return items.")
                    .font(Brand.font(12))
                    .foregroundStyle(Brand.muted)

                TextField("", text: $orderIdText, prompt: Text("Order ID (optional)").foregroundStyle(Brand.muted))
                    .keyboardType(.numberPad)
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.card)

                TextField("", text: $message, prompt: Text("Describe what happened (min 10 characters)...").foregroundStyle(Brand.muted), axis: .vertical)
                    .lineLimit(4...6)
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.card)

                if let error {
                    Text(error)
                        .font(Brand.font(12.5))
                        .foregroundStyle(Brand.danger)
                }

                Spacer()

                GradientButton(label: "Send request", loading: busy) {
                    Task { await submit() }
                }
            }
            .padding(20)
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle("New Support Request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func submit() async {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 10 else {
            error = "Tell us a little more (at least 10 characters)."
            return
        }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let topic = topics[selectedIndex]
            let oid = Int(orderIdText.trimmingCharacters(in: .whitespaces))
            let id = try await CommerceService.createTicket(orderId: oid, type: topic.1, subject: topic.0, message: trimmed)
            dismiss()
            onCreated(id, topic.0)
        } catch {
            self.error = apiMessage(error)
        }
    }
}

private struct FlowTopicChips: View {
    let topics: [String]
    @Binding var selectedIndex: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(topics.enumerated()), id: \.offset) { idx, title in
                    let selected = idx == selectedIndex
                    Button {
                        selectedIndex = idx
                    } label: {
                        Text(title)
                            .font(Brand.font(13, weight: .semibold))
                            .foregroundStyle(selected ? .white : Brand.violetDeep)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(selected ? Brand.violet : Brand.lavenderTile))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct SupportChatView: View {
    let ticketId: Int
    let subject: String
    @EnvironmentObject private var appState: AppState

    @State private var thread: SupportThread?
    @State private var loading = true
    @State private var replyText = ""
    @State private var sending = false

    var body: some View {
        VStack(spacing: 0) {
            if loading && thread == nil {
                ProgressView("Loading conversation...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            if let t = thread {
                                ForEach(t.messages) { msg in
                                    let isCustomer = msg.sender.uppercased() == "CUSTOMER"
                                    HStack {
                                        if isCustomer { Spacer(minLength: 48) }
                                        VStack(alignment: isCustomer ? .trailing : .leading, spacing: 4) {
                                            Text(msg.message)
                                                .font(Brand.font(13.5))
                                                .foregroundStyle(isCustomer ? .white : Brand.ink)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 10)
                                                .background {
                                                    if isCustomer {
                                                        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.buttonGradient)
                                                    } else {
                                                        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white)
                                                    }
                                                }
                                            if let time = OrderDateHelper.format(msg.createdAt) {
                                                Text(time)
                                                    .font(Brand.font(10.5))
                                                    .foregroundStyle(Brand.faint)
                                            }
                                        }
                                        if !isCustomer { Spacer(minLength: 48) }
                                    }
                                    .id(msg.id)
                                }
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: thread?.messages.count ?? 0) { _, _ in
                        if let lastId = thread?.messages.last?.id {
                            withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                        }
                    }
                }

                HStack(spacing: 10) {
                    TextField("", text: $replyText, prompt: Text("Write a reply...").foregroundStyle(Brand.muted), axis: .vertical)
                        .lineLimit(1...4)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .styledInputField(cornerRadius: 20, fill: Brand.card)
                    Button {
                        Task { await send() }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(replyText.trimmingCharacters(in: .whitespaces).isEmpty ? Brand.lilac : Brand.violet)
                    }
                    .disabled(sending || replyText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .liquidGlassControl(cornerRadius: 22, tint: .white, tintOpacity: 0.78)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle(subject)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            while !Task.isCancelled {
                if let latest = try? await CommerceService.supportThread(ticketId: ticketId) {
                    thread = latest
                }
                loading = false
                try? await Task.sleep(for: .seconds(8))
            }
        }
    }

    private func send() async {
        let txt = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !txt.isEmpty else { return }
        sending = true
        defer { sending = false }
        do {
            thread = try await CommerceService.supportReply(ticketId: ticketId, message: txt)
            replyText = ""
        } catch {
            appState.showToast(apiMessage(error), isError: true)
        }
    }
}

// MARK: - Legal & Company Info

struct LegalCenterView: View {
    @State private var docs: [LegalSummary] = []
    @State private var loading = true
    @State private var error: Error?

    var body: some View {
        Group {
            if loading && docs.isEmpty {
                SimpleListSkeleton(rows: 5)
            } else if let error, docs.isEmpty {
                ErrorStateView(error: error, title: "Couldn't load policies") {
                    Task { await load() }
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(docs) { doc in
                            NavigationLink {
                                LegalDocumentView(slug: doc.slug, initialTitle: doc.title)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(doc.title)
                                            .font(Brand.font(14.5, weight: .bold))
                                            .foregroundStyle(Brand.ink)
                                        if !doc.summary.isEmpty {
                                            Text(doc.summary)
                                                .font(Brand.font(12.5))
                                                .foregroundStyle(Brand.muted)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(Brand.lilac)
                                }
                                .padding(14)
                                .liquidGlassCard(cornerRadius: 18)
                            }
                            .buttonStyle(.plain)
                        }

                        NavigationLink {
                            HelpContactView()
                        } label: {
                            HStack {
                                Label("Contact & Grievance Redressal", systemImage: "building.2.fill")
                                    .font(Brand.font(14, weight: .semibold))
                                    .foregroundStyle(Brand.violetDeep)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Brand.lilac)
                            }
                            .padding(14)
                            .liquidGlassCard(cornerRadius: 18, tint: Brand.lavender, tintOpacity: 0.95)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Legal & Policies")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        loading = docs.isEmpty
        error = nil
        do {
            docs = try await CommerceService.legalList()
        } catch {
            self.error = error
        }
        loading = false
    }
}

struct LegalDocumentView: View {
    let slug: String
    let initialTitle: String

    @State private var doc: LegalDocument?
    @State private var loading = true
    @State private var error: Error?

    var body: some View {
        Group {
            if loading && doc == nil {
                ProgressView("Loading document...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error, doc == nil {
                ErrorStateView(error: error, title: "Couldn't load document") {
                    Task { await load() }
                }
            } else if let d = doc {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !d.effectiveDate.isEmpty || !d.version.isEmpty {
                            StatusPill(
                                label: ["Version \(d.version)", d.effectiveDate]
                                    .filter { !$0.isEmpty && $0 != "Version " }
                                    .joined(separator: " · ")
                            )
                        }
                        ForEach(d.blocks) { block in
                            blockView(block)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle(doc?.title ?? initialTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder
    private func blockView(_ b: LegalBlock) -> some View {
        switch b.type.lowercased() {
        case "h1", "h2":
            Text(b.text ?? "")
                .font(Brand.font(17, weight: .bold))
                .foregroundStyle(Brand.ink)
                .padding(.top, 6)
        case "h3":
            Text(b.text ?? "")
                .font(Brand.font(15, weight: .semibold))
                .foregroundStyle(Brand.violetDeep)
                .padding(.top, 4)
        case "ul", "list":
            VStack(alignment: .leading, spacing: 6) {
                ForEach(b.items, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .font(Brand.font(14, weight: .bold))
                            .foregroundStyle(Brand.violet)
                        Text(line)
                            .font(Brand.font(13.5))
                            .foregroundStyle(Brand.inkSoft)
                    }
                }
            }
        case "table":
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(b.rows.enumerated()), id: \.offset) { idx, row in
                    HStack(alignment: .top) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(cell)
                                .font(Brand.font(12, weight: idx == 0 ? .bold : .regular))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.vertical, 4)
                    Divider()
                }
            }
            .padding(12)
            .liquidGlassCard(cornerRadius: 14)
        default:
            if let text = b.text, !text.isEmpty {
                Text(text)
                    .font(Brand.font(13.5))
                    .foregroundStyle(Brand.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func load() async {
        loading = doc == nil
        error = nil
        do {
            doc = try await CommerceService.legalDocument(slug: slug)
        } catch {
            self.error = error
        }
        loading = false
    }
}

struct HelpContactView: View {
    @Environment(\.openURL) private var openURL
    @State private var info: CompanyInfo?
    @State private var loading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if loading && info == nil {
                    ProgressView("Loading company info...")
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else if let c = info {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(c.brandName)
                            .font(Brand.font(20, weight: .heavy))
                            .foregroundStyle(Brand.ink)
                        if !c.legalName.isEmpty {
                            Text(c.legalName)
                                .font(Brand.font(13.5, weight: .semibold))
                                .foregroundStyle(Brand.violetDeep)
                        }
                        if !c.address.isEmpty {
                            Text(c.address)
                                .font(Brand.font(13))
                                .foregroundStyle(Brand.muted)
                        }
                        if !c.cin.isEmpty {
                            Text("CIN: \(c.cin)")
                                .font(Brand.font(12))
                                .foregroundStyle(Brand.muted)
                        }
                        if !c.gstin.isEmpty {
                            Text("GSTIN: \(c.gstin)")
                                .font(Brand.font(12))
                                .foregroundStyle(Brand.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Customer Support")
                            .font(Brand.font(15, weight: .bold))
                        if !c.supportHours.isEmpty {
                            Text("Hours: \(c.supportHours)")
                                .font(Brand.font(12.5))
                                .foregroundStyle(Brand.muted)
                        }
                        if !c.supportEmail.isEmpty {
                            Button {
                                if let url = URL(string: "mailto:\(c.supportEmail)") { openURL(url) }
                            } label: {
                                Label(c.supportEmail, systemImage: "envelope.fill")
                                    .font(Brand.font(13.5, weight: .semibold))
                            }
                        }
                        if !c.supportPhone.isEmpty {
                            Button {
                                if let url = URL(string: "tel:\(c.supportPhone)") { openURL(url) }
                            } label: {
                                Label(c.supportPhone, systemImage: "phone.fill")
                                    .font(Brand.font(13.5, weight: .semibold))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 20)

                    if !c.grievance.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Grievance Officer")
                                .font(Brand.font(15, weight: .bold))
                            if let name = c.grievance["name"] {
                                Text("Name: \(String(describing: name))")
                                    .font(Brand.font(13))
                            }
                            if let designation = c.grievance["designation"] {
                                Text("Designation: \(String(describing: designation))")
                                    .font(Brand.font(13))
                                    .foregroundStyle(Brand.muted)
                            }
                            if let email = c.grievance["email"] {
                                Text("Email: \(String(describing: email))")
                                    .font(Brand.font(13))
                                    .foregroundStyle(Brand.violet)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .liquidGlassCard(cornerRadius: 20)
                    }
                }
            }
            .padding(16)
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Company & Contact")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            info = try? await CommerceService.companyInfo()
            loading = false
        }
    }
}

// MARK: - Admin / Seller Analytics

struct AnalyticsView: View {
    @State private var data: AnalyticsData?
    @State private var loading = true
    @State private var error: Error?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        Group {
            if loading && data == nil {
                ProgressView("Loading analytics...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error, data == nil {
                ErrorStateView(error: error, title: "Couldn't load analytics") {
                    Task { await load() }
                }
            } else if let a = data {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        statCard(title: "Total Orders", value: "\(a.totalOrders)", icon: "shippingbox.fill")
                        statCard(title: "Total Revenue", value: rupees(a.totalRevenue), icon: "indianrupeesign.circle.fill")
                        statCard(title: "Products", value: "\(a.totalProducts)", icon: "cube.box.fill")
                        statCard(title: "Shops", value: "\(a.totalShops)", icon: "storefront.fill")
                        statCard(title: "Categories", value: "\(a.totalCategories)", icon: "square.grid.2x2.fill")
                        statCard(title: "Users", value: "\(a.totalUsers)", icon: "person.2.fill")
                    }
                    .padding(16)
                }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Analytics")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func statCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Brand.violet)
            Text(value)
                .font(Brand.font(20, weight: .heavy))
                .foregroundStyle(Brand.ink)
            Text(title)
                .font(Brand.font(12.5))
                .foregroundStyle(Brand.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .liquidGlassCard(cornerRadius: 18)
    }

    private func load() async {
        loading = data == nil
        error = nil
        do {
            data = try await CommerceService.fetchAnalytics()
        } catch {
            self.error = error
        }
        loading = false
    }
}
