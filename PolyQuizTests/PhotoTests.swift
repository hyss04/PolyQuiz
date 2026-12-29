//
//  PhotoTests.swift
//  PolyQuizTests — Yusuf (202305253), profile pictures
//

import Foundation
import Testing
import UIKit
@testable import PolyQuiz

struct PhotoCropTests {
    /// A plain 400 × 200 test image (wider than tall).
    let wide = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 200)).image { context in
        UIColor.systemTeal.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
    }

    @Test func photoAlwaysCoversTheSquare() {
        let crop = PhotoCropViewModel(image: wide)
        let size = crop.displayedSize(side: 300)
        #expect(size.height == 300)
        #expect(size.width == 600)
    }

    @Test func dragStopsAtTheEdge() {
        let crop = PhotoCropViewModel(image: wide)
        crop.dragChanged(by: CGSize(width: 1000, height: 1000), side: 300)
        #expect(crop.offset.width == 150)      // (600 − 300) / 2
        #expect(crop.offset.height == 0)       // already exactly as tall as the square
    }

    @Test func zoomStaysBetweenOneAndFour() {
        let crop = PhotoCropViewModel(image: wide)
        crop.pinchChanged(by: 0.2, side: 300)
        #expect(crop.scale == 1)
        crop.pinchChanged(by: 10, side: 300)
        #expect(crop.scale == PhotoCropViewModel.maxScale)
        crop.reset()
        #expect(crop.scale == 1 && crop.offset == .zero)
    }

    @Test func cropMakesA512SquareJPEG() throws {
        let crop = PhotoCropViewModel(image: wide)
        let data = try #require(crop.crop(side: 300))
        let image = try #require(UIImage(data: data))
        #expect(image.size == CGSize(width: 512, height: 512))
    }
}

struct AvatarURLTests {
    @Test func asksCloudinaryForASmallFaceCrop() {
        let url = avatarURL("https://res.cloudinary.com/hbiaylul/image/upload/v1/u_1.jpg", size: 120)
        #expect(url?.absoluteString ==
                "https://res.cloudinary.com/hbiaylul/image/upload/c_fill,g_face,w_120,h_120,q_auto,f_auto/v1/u_1.jpg")
    }

    @Test func otherAddressesAreUnchanged() {
        #expect(avatarURL("https://example.com/a.png")?.absoluteString == "https://example.com/a.png")
    }

    @Test func noAddressNoURL() {
        #expect(avatarURL(nil) == nil)
        #expect(avatarURL("") == nil)
    }
}

struct EditProfileTests {
    @Test func usernameRules() {
        let form = EditProfileViewModel(user: TestData.user(), uploader: FakeUploader())
        form.username = "   "
        #expect(form.validate() == false)
        #expect(form.usernameError == "Enter a username")
        form.username = String(repeating: "a", count: 31)
        #expect(form.validate() == false)
        #expect(form.usernameError == "Use 30 characters or fewer")
        form.username = "Yusuf"
        #expect(form.validate() == true)
    }

    @Test func toggleFavourites() {
        let form = EditProfileViewModel(user: TestData.user(favourites: ["Science"]), uploader: FakeUploader())
        form.toggle("Science")
        form.toggle("Bahrain")
        #expect(form.favourites == ["Bahrain"])
    }

    @Test func photoStates() {
        let form = EditProfileViewModel(user: TestData.user(photo: "https://example.com/me.jpg"),
                                        uploader: FakeUploader())
        guard case .saved = form.photoPreview else { Issue.record("expected the saved photo"); return }

        form.removePhoto()
        #expect(form.hasPhoto == false)

        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).jpegData(withCompressionQuality: 0.8) { _ in }
        form.useCroppedPhoto(jpeg)
        guard case .new = form.photoPreview else { Issue.record("expected the new photo"); return }
        #expect(form.cropping == nil)
    }
}
