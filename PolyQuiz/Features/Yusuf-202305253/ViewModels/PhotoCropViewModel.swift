//
//  PhotoCropViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  State of the "Move and scale" screen that appears after picking a photo.
//

import Observation
import UIKit

/// The player drags and pinches the photo inside a circle; `crop()` then draws exactly what
/// is inside the circle's square into a 512 × 512 JPEG for upload.
@Observable
final class PhotoCropViewModel: Identifiable {
    let id = UUID()
    let image: UIImage

    /// 1 = the photo just fills the square; up to 4× zoom.
    private(set) var scale: CGFloat = 1
    /// How far the photo's centre is moved from the square's centre, in points.
    private(set) var offset: CGSize = .zero

    // Values when the current gesture started.
    private var startScale: CGFloat = 1
    private var startOffset: CGSize = .zero

    static let maxScale: CGFloat = 4
    static let outputSize: CGFloat = 512

    init(image: UIImage) {
        self.image = image
    }

    // MARK: Gestures

    func pinchChanged(by magnification: CGFloat, side: CGFloat) {
        scale = min(max(startScale * magnification, 1), Self.maxScale)
        offset = clamped(offset, side: side)
    }

    func dragChanged(by translation: CGSize, side: CGFloat) {
        let moved = CGSize(width: startOffset.width + translation.width,
                           height: startOffset.height + translation.height)
        offset = clamped(moved, side: side)
    }

    func gestureEnded() {
        startScale = scale
        startOffset = offset
    }

    func reset() {
        scale = 1
        offset = .zero
        gestureEnded()
    }

    // MARK: Layout

    /// Size of the photo on screen: it always covers the square, then is zoomed by `scale`.
    func displayedSize(side: CGFloat) -> CGSize {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return CGSize(width: side, height: side) }
        let fill = side / min(size.width, size.height)
        return CGSize(width: size.width * fill * scale, height: size.height * fill * scale)
    }

    /// Keeps the photo covering the whole square, so there are never empty corners.
    private func clamped(_ proposed: CGSize, side: CGFloat) -> CGSize {
        let shown = displayedSize(side: side)
        let maxX = max((shown.width - side) / 2, 0)
        let maxY = max((shown.height - side) / 2, 0)
        return CGSize(width: min(max(proposed.width, -maxX), maxX),
                      height: min(max(proposed.height, -maxY), maxY))
    }

    // MARK: Crop

    /// Draws the part of the photo inside the square (as seen on screen, `side` points wide)
    /// into a 512 × 512 JPEG. Drawing through UIKit also fixes the photo's rotation.
    func crop(side: CGFloat) -> Data? {
        let shown = displayedSize(side: side)
        let factor = Self.outputSize / side
        let rect = CGRect(x: (side / 2 + offset.width - shown.width / 2) * factor,
                          y: (side / 2 + offset.height - shown.height / 2) * factor,
                          width: shown.width * factor,
                          height: shown.height * factor)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: Self.outputSize, height: Self.outputSize),
                                               format: format)
        let cropped = renderer.image { _ in image.draw(in: rect) }
        return cropped.jpegData(compressionQuality: 0.8)
    }
}
