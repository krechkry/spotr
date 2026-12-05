import SwiftUI

/// Udaje o skateparku a pumptracku ve formulari pridani spotu (od 2026-12-05). Vsechno nepovinne,
/// misto vyhazovani. `Field` je druh pole formulare, ve kterem to je (kvuli klavesnici a posunu).
struct ParkFields<Field: Hashable>: View {
    @Binding var park: ParkInfo
    var focus: FocusState<Field?>.Binding
    let hoursField: Field
    let websiteField: Field
    let addressField: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Indoor or outdoor", systemImage: "house.fill", isOptional: true)
                ParkCoverPicker(selection: $park.cover)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Free or paid", systemImage: "creditcard.fill", isOptional: true)
                ParkFeePicker(selection: $park.fee)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Opening hours", systemImage: "clock.badge.checkmark.fill", isOptional: true)
                TextField("e.g. daily 9:00 to 21:00", text: $park.hours)
                    .focused(focus, equals: hoursField)
                    .limitedText($park.hours, .openingHours)
                    .modifier(FieldBox())
                    .id(hoursField)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Website", systemImage: "globe", isOptional: true)
                TextField("skatepark.com", text: $park.website)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused(focus, equals: websiteField)
                    .limitedText($park.website, .website)
                    .modifier(FieldBox())
                    .id(websiteField)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Address", systemImage: "signpost.right.fill", isOptional: true)
                TextField("Street, city", text: $park.address)
                    .focused(focus, equals: addressField)
                    .limitedText($park.address, .address)
                    .modifier(FieldBox())
                    .id(addressField)
            }
            if park.source == .osm {
                OSMCredit()
            }
        }
    }
}

/// Kryty / venku / nevim jako prepinac.
struct ParkCoverPicker: View {
    @Binding var selection: ParkCover?

    var body: some View {
        Picker("Indoor or outdoor", selection: $selection) {
            Text("Don't know").tag(ParkCover?.none)
            ForEach(ParkCover.allCases) { Text($0.name).tag(ParkCover?.some($0)) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

/// Zdarma / placene / nevim jako prepinac.
struct ParkFeePicker: View {
    @Binding var selection: ParkFee?

    var body: some View {
        Picker("Free or paid", selection: $selection) {
            Text("Don't know").tag(ParkFee?.none)
            ForEach(ParkFee.allCases) { Text($0.name).tag(ParkFee?.some($0)) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

/// Uvedeni zdroje u udaju z OpenStreetMap (licence ODbL to vyzaduje).
struct OSMCredit: View {
    var body: some View {
        Link(destination: URL(string: "https://www.openstreetmap.org/copyright")!) {
            Text(verbatim: "© OpenStreetMap contributors")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}

/// Udaje o parku v uprave spotu (systemovy formular).
struct ParkEditorSection: View {
    @Binding var park: ParkInfo

    var body: some View {
        Section {
            ParkCoverPicker(selection: $park.cover)
            ParkFeePicker(selection: $park.fee)
            TextField("Opening hours", text: $park.hours)
                .limitedText($park.hours, .openingHours)
            TextField("Website", text: $park.website)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .limitedText($park.website, .website)
            TextField("Address", text: $park.address)
                .limitedText($park.address, .address)
        } header: {
            OptionalHeader(title: "Park")
        } footer: {
            if park.source == .osm {
                OSMCredit()
            }
        }
    }
}

/// Nabidka "Je to <nazev>?" pri pridani spotu: park z mapovych dat u pinu. Ano doplni nazev, typ a udaje,
/// Ne nabidku schova. U udaju z OpenStreetMap je uvedeny zdroj.
struct ParkSuggestionRow: View {
    let candidate: ParkCandidate
    var onYes: () -> Void
    var onNo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(candidate.type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 35)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Is it \(candidate.name)?")
                        .font(.subheadline.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                Button(action: onYes) {
                    Text("Yes, fill it in")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Button(action: onNo) {
                    Text("No")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 70, height: 38)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .buttonStyle(.plain)
            if candidate.info.source == .osm {
                OSMCredit()
            }
        }
        .padding(12)
        .background(candidate.type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(candidate.type.color.opacity(0.5), lineWidth: 1.5))
    }

    /// Druh parku a co se doplni (adresa, oteviraci doba...).
    private var detail: String {
        let info = candidate.info
        var parts = [candidate.type.name]
        if !info.address.isEmpty { parts.append(info.address) }
        if !info.hours.isEmpty { parts.append(info.hours) }
        return parts.joined(separator: " · ")
    }
}
