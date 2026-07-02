import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

enum ProductImageProcessingService {
    private static let maxProcessingDimension: CGFloat = 720
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 24
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    static func foregroundImage(named assetName: String) async -> UIImage? {
        if let cached = cache.object(forKey: assetName as NSString) {
            return cached
        }

        guard let original = UIImage(named: assetName) else { return nil }
        let processed = await Task.detached(priority: .utility) {
            let prepared = resizedForProcessing(original)
            return removeBackground(from: prepared) ?? prepared
        }.value

        cache.setObject(processed, forKey: assetName as NSString, cost: processed.cacheCost)
        return processed
    }

    static func foregroundImage(from image: UIImage, cacheKey: String) async -> UIImage? {
        if let cached = cache.object(forKey: cacheKey as NSString) {
            return cached
        }

        let processed = await Task.detached(priority: .utility) {
            let prepared = resizedForProcessing(image)
            return removeBackground(from: prepared) ?? prepared
        }.value

        cache.setObject(processed, forKey: cacheKey as NSString, cost: processed.cacheCost)
        return processed
    }

    private static func resizedForProcessing(_ image: UIImage) -> UIImage {
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > maxProcessingDimension else { return image }

        let scale = maxProcessingDimension / longestSide
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false

        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private static func removeBackground(from image: UIImage) -> UIImage? {
        guard #available(iOS 17.0, *), let cgImage = image.cgImage else { return nil }

        do {
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try handler.perform([request])

            guard let observation = request.results?.first else { return nil }
            let maskBuffer = try observation.generateScaledMaskForImage(
                forInstances: observation.allInstances,
                from: handler
            )

            let input = CIImage(cgImage: cgImage)
            let mask = CIImage(cvPixelBuffer: maskBuffer)
            let clearBackground = CIImage(color: .clear).cropped(to: input.extent)
            let filter = CIFilter.blendWithMask()
            filter.inputImage = input
            filter.backgroundImage = clearBackground
            filter.maskImage = mask

            guard
                let output = filter.outputImage,
                let rendered = context.createCGImage(output, from: input.extent)
            else {
                return nil
            }

            return UIImage(cgImage: rendered, scale: image.scale, orientation: image.imageOrientation)
        } catch {
            return nil
        }
    }
}

private extension UIImage {
    var cacheCost: Int {
        guard let cgImage else { return 1 }
        return cgImage.bytesPerRow * cgImage.height
    }
}
