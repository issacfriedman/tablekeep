import SwiftUI
import VisionKit
import UIKit

struct DocumentScannerView: UIViewControllerRepresentable {
    let completion: ([UIImage]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScannerView
        init(parent: DocumentScannerView) { self.parent = parent }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            parent.completion((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
            parent.dismiss()
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.dismiss() }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { parent.dismiss() }
    }
}

struct CameraImagePicker: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraImagePicker
        init(parent: CameraImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.completion(info[.originalImage] as? UIImage); parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

struct CapturedPage: Identifiable {
    let id = UUID()
    var image: UIImage
    var warnings: [String] {
        var result = ImageQualityAssessor.warnings(for: image)
        if image.size.width < 1000 || image.size.height < 1000 { result.append("Low resolution") }
        let ratio = image.size.width / max(1, image.size.height)
        if ratio > 2.5 || ratio < 0.35 { result.append("Check framing") }
        return result
    }

    mutating func rotate() {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: image.size.height, height: image.size.width))
        image = renderer.image { context in
            context.cgContext.translateBy(x: image.size.height / 2, y: image.size.width / 2)
            context.cgContext.rotate(by: .pi / 2)
            image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2, width: image.size.width, height: image.size.height))
        }
    }
}

private enum ImageQualityAssessor {
    static func warnings(for image: UIImage) -> [String] {
        guard let cgImage = image.cgImage else { return ["Unreadable image"] }
        let width = 64, height = 64
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return [] }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        let normalized = pixels.map { Double($0) / 255.0 }
        let average = normalized.reduce(0, +) / Double(normalized.count)
        let variance = normalized.reduce(0) { $0 + pow($1 - average, 2) } / Double(normalized.count)
        let brightRatio = Double(normalized.filter { $0 > 0.97 }.count) / Double(normalized.count)
        let darkRatio = Double(normalized.filter { $0 < 0.08 }.count) / Double(normalized.count)
        var edgeEnergy = 0.0
        for y in 0..<height { for x in 1..<width { edgeEnergy += abs(normalized[y * width + x] - normalized[y * width + x - 1]) } }
        edgeEnergy /= Double(height * (width - 1))
        var warnings: [String] = []
        if variance.squareRoot() < 0.105 { warnings.append("Low contrast") }
        if brightRatio > 0.12 { warnings.append("Possible glare") }
        if darkRatio > 0.28 { warnings.append("Heavy shadows") }
        if edgeEnergy < 0.025 { warnings.append("Possible blur") }
        return warnings
    }
}
