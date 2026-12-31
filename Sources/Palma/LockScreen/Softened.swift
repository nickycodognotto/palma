import CoreImage

extension CGImage {
    /// A tiny blurred copy, to be drawn large. Made once, so the screen is not blurred at every frame.
    func softened() -> CGImage? {
        let image = CIImage(cgImage: self)
        let scale = 160 / max(image.extent.width, image.extent.height)
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let soft = small.clampedToExtent().applyingGaussianBlur(sigma: 4)
        return CIContext().createCGImage(soft, from: small.extent)
    }
}
