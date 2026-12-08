import MapKit
import SwiftUI

struct AddressListView: View {
    @EnvironmentObject private var appState: AppState
    var selectable: Bool = false
    var onSelect: ((AddressModel) -> Void)? = nil

    @State private var showAdd = false
    @State private var editing: AddressModel? = nil
    @State private var deletingTarget: AddressModel? = nil

    var body: some View {
        Group {
            if appState.addresses.isEmpty {
                EmptyStateView(
                    icon: "mappin.and.ellipse",
                    title: "No saved addresses",
                    message: "Add a delivery address so shops know where to deliver.",
                    actionLabel: "Add address"
                ) {
                    showAdd = true
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(appState.addresses) { addr in
                            addressCard(addr)
                        }
                    }
                    .padding(14)
                    .padding(.bottom, 24)
                }
                .refreshable { await appState.refreshAddresses() }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle(selectable ? "Choose address" : "My Addresses")
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenPushed()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Brand.actionAccent)
                }
            }
        }
        .navigationDestination(isPresented: $showAdd) { AddressFormView() }
        .navigationDestination(item: $editing) { addr in AddressFormView(existing: addr) }
        .alert(
            "Remove address?",
            isPresented: Binding(
                get: { deletingTarget != nil },
                set: { if !$0 { deletingTarget = nil } }
            )
        ) {
            Button("Cancel", role: .cancel) { deletingTarget = nil }
            Button("Delete", role: .destructive) {
                if let target = deletingTarget {
                    deletingTarget = nil
                    Task { try? await appState.deleteAddress(id: target.id) }
                }
            }
        } message: {
            Text(deletingTarget?.shortLine ?? "This delivery address will be deleted.")
        }
        .task { await appState.refreshAddresses() }
    }

    private func addressCard(_ addr: AddressModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Brand.lavenderTile)
                        .frame(width: 30, height: 30)
                    Image(systemName: addressIcon(addr.type))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Brand.actionAccent)
                }
                StatusPill(label: addr.type)
                if addr.isDefault {
                    StatusPill(label: "DEFAULT", fg: Brand.success, bg: Brand.successBg)
                }
                Spacer()
                if !addr.isDefault {
                    Button {
                        Task { try? await appState.setDefaultAddress(id: addr.id) }
                    } label: {
                        Text("Set default")
                            .font(Brand.font(11.5, weight: .bold))
                            .foregroundStyle(Brand.actionAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Brand.lavenderTile))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("\(addr.name) · \(addr.phone)")
                .font(Brand.font(14, weight: .bold))
                .foregroundStyle(Brand.ink)
            Text(addr.shortLine)
                .font(Brand.font(13))
                .foregroundStyle(Brand.muted)
                .lineSpacing(1.5)

            HStack(spacing: 12) {
                Button { editing = addr } label: {
                    Label("Edit", systemImage: "pencil")
                        .font(Brand.font(12, weight: .semibold))
                        .foregroundStyle(Brand.inkSoft)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Brand.page))
                }
                .buttonStyle(.plain)

                Button { deletingTarget = addr } label: {
                    Label("Delete", systemImage: "trash")
                        .font(Brand.font(12, weight: .semibold))
                        .foregroundStyle(Brand.danger)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Brand.dangerBg))
                }
                .buttonStyle(.plain)

                Spacer()

                if selectable {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Brand.actionAccent)
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18)
        .overlay {
            if addr.isDefault {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Brand.actionAccent.opacity(0.45), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if selectable { onSelect?(addr) }
        }
    }

    private func addressIcon(_ type: String) -> String {
        switch type.uppercased() {
        case "WORK", "OFFICE": "briefcase.fill"
        case "OTHER": "mappin.and.ellipse"
        default: "house.fill"
        }
    }
}

/// Fast Liquid Glass bottom sheet for switching default delivery address directly from Home/Food.
struct QuickAddressSwitcherSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var busyId: Int? = nil
    let onManageAll: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if appState.addresses.isEmpty {
                        EmptyStateView(
                            icon: "mappin.and.ellipse",
                            title: "No saved addresses",
                            message: "Add your delivery location to see nearby shops.",
                            actionLabel: "Add address"
                        ) {
                            dismiss()
                            onManageAll()
                        }
                    } else {
                        ForEach(appState.addresses) { addr in
                            Button {
                                guard !addr.isDefault, busyId == nil else {
                                    if addr.isDefault { dismiss() }
                                    return
                                }
                                busyId = addr.id
                                UISelectionFeedbackGenerator().selectionChanged()
                                Task {
                                    try? await appState.setDefaultAddress(id: addr.id)
                                    busyId = nil
                                    dismiss()
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(addr.isDefault ? Brand.actionAccent.opacity(0.16) : Brand.lavenderTile)
                                            .frame(width: 38, height: 38)
                                        Image(systemName: addr.type.uppercased() == "WORK" ? "briefcase.fill" : "house.fill")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(Brand.actionAccent)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(addr.type.capitalized)
                                                .font(Brand.font(14, weight: .bold))
                                                .foregroundStyle(Brand.ink)
                                            if addr.isDefault {
                                                StatusPill(label: "ACTIVE", fg: Brand.success, bg: Brand.successBg)
                                            }
                                        }
                                        Text(addr.shortLine)
                                            .font(Brand.font(12))
                                            .foregroundStyle(Brand.muted)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    if busyId == addr.id {
                                        ProgressView().tint(Brand.actionAccent)
                                    } else {
                                        Image(systemName: addr.isDefault ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 19))
                                            .foregroundStyle(addr.isDefault ? Brand.actionAccent : Brand.faint)
                                    }
                                }
                                .padding(13)
                                .liquidGlassCard(cornerRadius: 16)
                                .overlay {
                                    if addr.isDefault {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Brand.actionAccent.opacity(0.5), lineWidth: 1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button {
                        dismiss()
                        onManageAll()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                            Text("Add or manage addresses")
                        }
                        .font(Brand.font(14, weight: .bold))
                        .foregroundStyle(Brand.actionAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.28, isInteractive: true)
                    }
                    .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle("Delivering to")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Brand.actionAccent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct AddressFormView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    var existing: AddressModel? = nil

    @State private var name = ""
    @State private var phone = ""
    @State private var line1 = ""
    @State private var line2 = ""
    @State private var city = ""
    @State private var stateName = ""
    @State private var pincode = ""
    @State private var type = "HOME"
    @State private var isDefault = false
    @State private var lat: Double? = nil
    @State private var lng: Double? = nil
    @State private var saving = false
    @State private var showMap = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                formSection("Location Pin") {
                    VStack(alignment: .leading, spacing: 10) {
                        Button {
                            showMap = true
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Brand.lavenderTile)
                                        .frame(width: 36, height: 36)
                                    Image(systemName: "map.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Brand.actionAccent)
                                }
                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(lat == nil ? "Pick exact location on Apple Maps" : "Location pinned")
                                        .font(Brand.font(14, weight: .semibold))
                                        .foregroundStyle(Brand.ink)
                                    if let lat, let lng {
                                        Text(String(format: "%.4f, %.4f", lat, lng))
                                            .font(Brand.font(11.5, weight: .medium))
                                            .foregroundStyle(Brand.muted)
                                    } else {
                                        Text("Tap to drop your delivery pin")
                                            .font(Brand.font(11.5))
                                            .foregroundStyle(Brand.muted)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(Brand.muted)
                            }
                            .padding(12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if let lat, let lng, let prob = appState.serviceArea?.problem(lat: lat, lng: lng, pincode: pincode) {
                            NoticeBox(icon: "location.slash", fg: Brand.danger, bg: Brand.dangerBg, text: prob)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 12)
                        }
                    }
                }

                formSection("Contact") {
                    VStack(spacing: 10) {
                        formField("Full name", text: $name, capitalization: .words)
                        formField("10-digit mobile number", text: $phone, keyboard: .numberPad)
                    }
                    .padding(12)
                }

                formSection("Address") {
                    VStack(spacing: 10) {
                        formField("House / Flat / Building", text: $line1, capitalization: .words)
                        formField("Street / Landmark (optional)", text: $line2, capitalization: .words)
                        HStack(spacing: 10) {
                            formField("City / Town", text: $city, capitalization: .words)
                            formField("State", text: $stateName, capitalization: .words)
                        }
                        formField("PIN code", text: $pincode, keyboard: .numberPad)
                    }
                    .padding(12)
                }

                formSection("Label & Default") {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            ForEach([("HOME", "Home", "house.fill"), ("WORK", "Work", "briefcase.fill"), ("OTHER", "Other", "mappin.and.ellipse")], id: \.0) { value, title, icon in
                                let active = type.uppercased() == value
                                Button {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    withAnimation(.snappy(duration: 0.2)) { type = value }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: icon)
                                            .font(.system(size: 12, weight: .semibold))
                                        Text(title)
                                            .font(Brand.font(13, weight: .semibold))
                                    }
                                    .foregroundStyle(active ? .white : Brand.inkSoft)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(active ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.page))
                                    )
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(active ? .clear : Brand.line, lineWidth: 0.8)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Rectangle()
                            .fill(Brand.line.opacity(0.65))
                            .frame(height: 0.75)

                        HStack {
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text("Set as default address")
                                    .font(Brand.font(14, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                Text("Pre-selected at checkout & home")
                                    .font(Brand.font(11.5))
                                    .foregroundStyle(Brand.muted)
                            }
                            Spacer()
                            LiquidGlassToggle(isOn: $isDefault)
                        }
                    }
                    .padding(14)
                }
            }
            .padding(14)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GradientButton(label: existing == nil ? "Save address" : "Update address", loading: saving) {
                Task { await save() }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.34, shadowOpacity: 0.10)
            .padding(.horizontal, 10)
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle(existing == nil ? "Add address" : "Edit address")
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenPushed()
        .onAppear {
            if let e = existing, name.isEmpty {
                name = e.name; phone = e.phone; line1 = e.addressLine1
                line2 = e.addressLine2 ?? ""; city = e.city; stateName = e.state
                pincode = e.pincode; type = e.type; isDefault = e.isDefault
                lat = e.latitude; lng = e.longitude
            }
        }
        .navigationDestination(isPresented: $showMap) {
            MapPickerView(initialLat: lat, initialLng: lng) { picked in
                lat = picked.latitude
                lng = picked.longitude
                if line1.isEmpty, let l1 = picked.line1 { line1 = l1 }
                if line2.isEmpty, let l2 = picked.line2 { line2 = l2 }
                if let c = picked.city, !c.isEmpty { city = c }
                if let s = picked.state, !s.isEmpty { stateName = s }
                if let p = picked.pincode, !p.isEmpty { pincode = p }
            }
        }
    }

    private func formSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title.uppercased())
                .font(Brand.font(11, weight: .bold))
                .tracking(0.85)
                .foregroundStyle(Brand.muted)
                .padding(.horizontal, 4)
            content()
                .liquidGlassCard(cornerRadius: 18)
        }
    }

    private func formField(
        _ placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .never
    ) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundStyle(Brand.muted))
            .font(Brand.font(14))
            .keyboardType(keyboard)
            .textInputAutocapitalization(capitalization)
            .padding(.horizontal, 12)
            .frame(height: 44)
            .styledInputField(cornerRadius: 12, fill: Brand.page)
    }

    private func save() async {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty,
              !phone.trimmingCharacters(in: .whitespaces).isEmpty,
              !line1.trimmingCharacters(in: .whitespaces).isEmpty,
              !city.trimmingCharacters(in: .whitespaces).isEmpty,
              !pincode.trimmingCharacters(in: .whitespaces).isEmpty else {
            appState.showToast("Please fill in all required fields", isError: true)
            return
        }
        saving = true
        var body: [String: Any] = [
            "name": name.trimmingCharacters(in: .whitespaces),
            "phone": phone.trimmingCharacters(in: .whitespaces),
            "addressLine1": line1.trimmingCharacters(in: .whitespaces),
            "addressLine2": line2.trimmingCharacters(in: .whitespaces),
            "city": city.trimmingCharacters(in: .whitespaces),
            "state": stateName.trimmingCharacters(in: .whitespaces),
            "pincode": pincode.trimmingCharacters(in: .whitespaces),
            "type": type,
            "isDefault": isDefault,
        ]
        if let lat, let lng { body["latitude"] = lat; body["longitude"] = lng }
        do {
            if let existing {
                try await appState.updateAddress(id: existing.id, body: body)
            } else {
                try await appState.createAddress(body)
            }
            dismiss()
        } catch {
            appState.showToast(apiMessage(error), isError: true)
        }
        saving = false
    }
}

struct MapPickerResult {
    let latitude: Double
    let longitude: Double
    let line1: String?
    let line2: String?
    let city: String?
    let state: String?
    let pincode: String?
}

struct MapPickerView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let initialLat: Double?
    let initialLng: Double?
    let onConfirm: (MapPickerResult) -> Void

    @State private var cameraPos: MapCameraPosition = .automatic
    @State private var centerLat: Double = 34.42008
    @State private var centerLng: Double = 74.638792
    @State private var place: PlaceResult? = nil
    @State private var resolving = false
    @State private var searchQuery = ""
    @State private var searchResults: [PlaceResult] = []
    @State private var lookupTask: Task<Void, Never>? = nil
    @State private var searchTask: Task<Void, Never>? = nil

    var body: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                Map(position: $cameraPos) {
                    if let area = appState.serviceArea, area.enabled {
                        MapCircle(
                            center: CLLocationCoordinate2D(latitude: area.centerLat, longitude: area.centerLng),
                            radius: area.radiusKm * 1000
                        )
                        .foregroundStyle(Brand.violet.opacity(0.08))
                        .stroke(Brand.violet, lineWidth: 2)
                    }
                }
                .onMapCameraChange(frequency: .onEnd) { ctx in
                    centerLat = ctx.region.center.latitude
                    centerLng = ctx.region.center.longitude
                    reverseLookup()
                }

                // Fixed center pin
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(Brand.violet)
                    .shadow(radius: 4)
                    .offset(y: -18)
            }

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Brand.muted)
                    TextField("", text: $searchQuery, prompt: Text("Search village, market or landmark…").foregroundStyle(Brand.muted))
                        .font(Brand.font(13.5))
                        .foregroundStyle(Brand.ink)
                        .tint(Brand.actionAccent)
                        .onChange(of: searchQuery) { _, val in
                            searchTask?.cancel()
                            let trimmed = val.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard trimmed.count >= 2 else {
                                searchResults = []
                                return
                            }
                            searchTask = Task {
                                try? await Task.sleep(for: .milliseconds(320))
                                guard !Task.isCancelled else { return }
                                let results = (try? await MapsService.search(trimmed, lat: centerLat, lng: centerLng)) ?? []
                                if !Task.isCancelled {
                                    searchResults = results
                                }
                            }
                        }
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .liquidGlassControl(cornerRadius: 14, tint: .white, tintOpacity: 0.78, isInteractive: true)
                .padding(.horizontal, 14)

                if !searchResults.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(searchResults) { res in
                                Button {
                                    centerLat = res.lat; centerLng = res.lng
                                    cameraPos = .region(MKCoordinateRegion(
                                        center: CLLocationCoordinate2D(latitude: res.lat, longitude: res.lng),
                                        span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                                    ))
                                    place = res
                                    searchResults = []
                                    searchQuery = ""
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(res.name ?? res.fullAddress ?? "").font(Brand.font(13.5, weight: .semibold)).foregroundStyle(Brand.ink)
                                        Text(res.subtitle).font(Brand.font(11.5)).foregroundStyle(Brand.muted)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                Divider()
                            }
                        }
                        .padding(12)
                    }
                    .frame(maxHeight: 190)
                    .liquidGlassControl(cornerRadius: 16, tint: .white, tintOpacity: 0.85)
                    .padding(.horizontal, 14)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 10) {
                    if resolving {
                        HStack { ProgressView().tint(Brand.violet); Text("Finding address…").font(Brand.font(13)) }
                    } else {
                        Text(place?.fullAddress ?? place?.subtitle ?? String(format: "%.5f, %.5f", centerLat, centerLng))
                            .font(Brand.font(13.5, weight: .semibold))
                            .foregroundStyle(Brand.ink)
                            .lineLimit(2)
                    }
                    if let prob = appState.serviceArea?.problem(lat: centerLat, lng: centerLng, pincode: place?.pincode) {
                        Text(prob).font(Brand.font(12)).foregroundStyle(Brand.danger)
                    }
                    GradientButton(label: "Confirm pin") {
                        onConfirm(MapPickerResult(
                            latitude: centerLat,
                            longitude: centerLng,
                            line1: place?.line1 ?? place?.name,
                            line2: place?.line2,
                            city: place?.city,
                            state: place?.state,
                            pincode: place?.pincode
                        ))
                        dismiss()
                    }
                }
                .padding(16)
                .liquidGlassControl(cornerRadius: 22, tint: .white, tintOpacity: 0.84)
                .padding(12)
            }
            .padding(.top, 10)
        }
        .navigationTitle("Pin delivery location")
        .hideTabBarWhenPushed()
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let cfg = try? await MapsService.config()
            centerLat = initialLat ?? cfg?.defaultLat ?? 34.42008
            centerLng = initialLng ?? cfg?.defaultLng ?? 74.638792
            cameraPos = .region(MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLng),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            ))
            reverseLookup()
        }
    }

    private func reverseLookup() {
        lookupTask?.cancel()
        lookupTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            resolving = true
            place = try? await MapsService.reverse(lat: centerLat, lng: centerLng)
            resolving = false
        }
    }
}
