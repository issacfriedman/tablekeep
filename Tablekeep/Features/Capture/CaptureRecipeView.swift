import SwiftUI
import PhotosUI
import VisionKit

struct CaptureRecipeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSettings.self) private var settings
    @State private var pages: [CapturedPage] = []
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var showScanner = false
    @State private var cropSelection: CropSelection?
    @State private var result: ExtractionResult?
    @State private var isProcessing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if pages.isEmpty { startView }
                else { pagesView }
            }
            .navigationTitle("Scan Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if !pages.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button("Extract") { Task { await extract() } }.disabled(isProcessing) }
                }
            }
            .sheet(isPresented: $showScanner) {
                DocumentScannerView { images in pages.append(contentsOf: images.map(CapturedPage.init)) }
            }
            .sheet(item: $cropSelection) { selection in
                CropPageView(image: selection.image) { cropped in
                    if let index = pages.firstIndex(where: { $0.id == selection.id }) { pages[index].image = cropped }
                }
            }
            .navigationDestination(item: $result) { result in
                RecipeEditorView(recipe: result.record, initialSaveAsDraft: false) { dismiss() }
            }
            .alert("Couldn’t process this scan", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("Keep editing", role: .cancel) {}
            } message: { Text(errorMessage ?? "") }
        }
    }

    private var startView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "doc.viewfinder").font(.system(size: 64)).foregroundStyle(TablekeepTheme.paprika)
            VStack(spacing: 8) {
                Text("Preserve the card. Use the recipe.").font(.title2.bold()).fontDesign(.serif)
                Text("Scan every side or page. You’ll review the text before anything is saved.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            VStack(spacing: 12) {
                Button { showScanner = true } label: { Label("Scan with Camera", systemImage: "camera.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(!VNDocumentCameraViewController.isSupported)
                PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 8, matching: .images) {
                    Label("Choose from Photos", systemImage: "photo.on.rectangle.angled").frame(maxWidth: .infinity)
                }.buttonStyle(.bordered).controlSize(.large)
            }
            Text("Images are saved on this device before AI processing. Only the pages you choose are sent to your configured provider.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
        }.padding(24).onChange(of: selectedPhotos) { _, items in Task { await load(items) } }
    }

    private var pagesView: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    ForEach($pages) { $page in
                        HStack(spacing: 12) {
                            Image(uiImage: page.image).resizable().scaledToFill().frame(width: 76, height: 94).clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 7) {
                                Text("Page \((pages.firstIndex(where: { $0.id == page.id }) ?? 0) + 1)").font(.headline)
                                if page.warnings.isEmpty { Label("Ready to recognize", systemImage: "checkmark.circle.fill").foregroundStyle(TablekeepTheme.sage) }
                                else { ForEach(page.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(TablekeepTheme.warning) } }
                            }.font(.caption)
                            Spacer()
                            Button { cropSelection = CropSelection(id: page.id, image: page.image) } label: { Image(systemName: "crop") }.buttonStyle(.borderless).accessibilityLabel("Crop page")
                            Button { page.rotate() } label: { Image(systemName: "rotate.right") }.buttonStyle(.borderless).accessibilityLabel("Rotate page")
                        }
                    }.onDelete { pages.remove(atOffsets: $0) }.onMove { pages.move(fromOffsets: $0, toOffset: $1) }
                } header: { Text("Review pages") } footer: { Text("Drag to reorder. Retake pages with glare, blur, shadows, or cut-off writing.") }
                Section {
                    Button { showScanner = true } label: { Label("Scan more pages", systemImage: "camera") }
                    PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 8, matching: .images) { Label("Add from Photos", systemImage: "photo.badge.plus") }
                }
            }
            if isProcessing {
                HStack { ProgressView(); Text("AI is reading and understanding the recipe…") }.padding()
            }
        }.onChange(of: selectedPhotos) { _, items in Task { await load(items) } }
    }

    private func load(_ items: [PhotosPickerItem]) async {
        var loaded: [CapturedPage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { loaded.append(CapturedPage(image: image)) }
        }
        pages.append(contentsOf: loaded); selectedPhotos = []
    }

    @MainActor private func extract() async {
        guard settings.hasAPIKey else {
            errorMessage = "Add your OpenAI API key in Settings first. Tablekeep uses the multimodal AI model—not local OCR—to understand recipe images."
            return
        }
        isProcessing = true
        defer { isProcessing = false }
        let images = pages.map(\.image)
        let imageData = images.compactMap { $0.jpegData(compressionQuality: 0.88) }
        var placeholder = RecipePayload.empty
        placeholder.title = "Processing Scan"
        let pending = RecipeRecord(payload: placeholder, images: imageData, isDraft: true)
        modelContext.insert(pending)
        try? modelContext.save()
        do {
            let payload = try await AIService.shared.extractRecipe(
                images: images, key: settings.apiKey, endpoint: settings.customEndpoint, model: settings.aiModel
            )
            pending.payload = payload
            try? modelContext.save()
            result = ExtractionResult(record: pending)
        } catch {
            pending.payload.title = "AI Extraction Failed"
            try? modelContext.save()
            errorMessage = "\(error.localizedDescription) The original images were kept in a draft so you can retry after fixing the AI settings."
        }
    }
}

private struct CropSelection: Identifiable {
    let id: UUID
    let image: UIImage
}

private struct CropPageView: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let completion: (UIImage) -> Void
    @State private var inset = 0.0

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                ZStack {
                    Image(uiImage: image).resizable().scaledToFit()
                    Rectangle().stroke(TablekeepTheme.paprika, lineWidth: 3).padding(inset * 240)
                }.padding()
                VStack { Text("Trim each edge"); Slider(value: $inset, in: 0...0.22); Text("\(Int(inset * 100))%").font(.caption).foregroundStyle(.secondary) }.padding(.horizontal)
                Spacer()
            }
            .navigationTitle("Crop Page").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { completion(cropped()); dismiss() } }
            }
        }
    }

    private func cropped() -> UIImage {
        guard inset > 0, let source = image.cgImage else { return image }
        let x = CGFloat(inset) * CGFloat(source.width)
        let y = CGFloat(inset) * CGFloat(source.height)
        let rect = CGRect(x: x, y: y, width: CGFloat(source.width) - 2 * x, height: CGFloat(source.height) - 2 * y).integral
        guard let result = source.cropping(to: rect) else { return image }
        return UIImage(cgImage: result, scale: image.scale, orientation: image.imageOrientation)
    }
}

private struct ExtractionResult: Identifiable, Hashable {
    let id = UUID()
    let record: RecipeRecord
    static func == (lhs: ExtractionResult, rhs: ExtractionResult) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
