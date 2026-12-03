import SwiftUI
import H3Core

struct ModelDropdown: View {
    @EnvironmentObject private var studio: Studio
    @State private var expanded = false
    @FocusState private var focusedModelID: String?

    private var orderedModels: [GenerationModel] {
        studio.models.filter { $0.mediaKind == .image } + studio.models.filter { $0.mediaKind == .video }
    }

    var body: some View {
        Button { expanded.toggle() } label: {
            HStack(spacing: 11) {
                modelIcon(studio.model.mediaKind)
                VStack(alignment: .leading, spacing: 3) {
                    Text(studio.model.name)
                        .font(Studi0Theme.font(size: 12, weight: .medium))
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(studio.model.isVideo ? "Video model" : "Image model")
                        .font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Studi0Theme.secondary.opacity(0.7))
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Studi0Theme.brand.opacity(expanded ? 0.5 : 0.16)))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(Studi0ButtonStyle())
        .disabled(studio.busy)
        .accessibilityIdentifier("modelDropdown")
        .accessibilityLabel("Model")
        .accessibilityValue("\(studio.model.name), \(studio.model.isVideo ? "Video model" : "Image model")")
        .accessibilityHint("Opens image and video model choices")
        .help(studio.model.guide)
        .popover(isPresented: $expanded, arrowEdge: .trailing) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        modelSection(.image, title: "Image models")
                        if studio.models.contains(where: { $0.mediaKind == .image }) && studio.models.contains(where: { $0.mediaKind == .video }) {
                            Divider().padding(.horizontal, 8)
                        }
                        modelSection(.video, title: "Video models")
                    }
                    .padding(12)
                    .background(OverlayScrollTreatment())
                }
                .frame(width: 360, height: min(480, CGFloat(studio.models.count) * 64 + 110))
                .background(Studi0Theme.card)
                .preferredColorScheme(.dark)
                .onAppear {
                    proxy.scrollTo(studio.modelID, anchor: .center)
                    focusedModelID = studio.modelID
                }
                .onChange(of: focusedModelID) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
                .onMoveCommand { direction in
                    guard direction == .up || direction == .down,
                          let index = orderedModels.firstIndex(where: { $0.id == focusedModelID }) else { return }
                    let next = index + (direction == .down ? 1 : -1)
                    if orderedModels.indices.contains(next) { focusedModelID = orderedModels[next].id }
                }
                .onExitCommand { expanded = false }
            }
        }
        .onChange(of: studio.busy) { _, busy in
            if busy { expanded = false }
        }
    }

    @ViewBuilder private func modelSection(_ kind: MediaKind, title: String) -> some View {
        let choices = studio.models.filter { $0.mediaKind == kind }
        if !choices.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Image(systemName: kind == .image ? "photo" : "film")
                        .foregroundStyle(Studi0Theme.brand)
                    Text(title.uppercased()).tracking(1)
                    Spacer()
                    Text("\(choices.count)").monospacedDigit()
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10).padding(.vertical, 7)

                ForEach(choices) { model in
                    Button {
                        guard !studio.busy else { return }
                        // Reopening and choosing the current model should preserve its settings.
                        if studio.modelID != model.id { studio.selectModel(model.id) }
                        expanded = false
                    } label: {
                        HStack(spacing: 11) {
                            modelIcon(kind)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(model.name)
                                    .font(Studi0Theme.font(size: 12, weight: .medium))
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(kind == .image ? "PNG image" : "\(model.fps) fps video")
                                    .font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Studi0Theme.brand)
                                .opacity(studio.modelID == model.id ? 1 : 0)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 8).padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Studi0Theme.brand.opacity(studio.modelID == model.id ? 0.08 : 0))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .contentShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(Studi0ButtonStyle())
                    .focusable()
                    .focused($focusedModelID, equals: model.id)
                    .id(model.id)
                    .help(model.guide)
                    .accessibilityIdentifier("modelChoice-\(model.id)")
                    .accessibilityAddTraits(studio.modelID == model.id ? .isSelected : [])
                }
            }
        }
    }

    private func modelIcon(_ kind: MediaKind) -> some View {
        Image(systemName: kind == .image ? "photo" : "film")
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Studi0Theme.brand)
            .frame(width: 30, height: 30)
            .background(Studi0Theme.brand.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .accessibilityHidden(true)
    }
}
