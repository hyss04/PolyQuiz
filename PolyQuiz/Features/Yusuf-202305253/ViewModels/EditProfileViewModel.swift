//
//  EditProfileViewModel.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//

import Foundation
import Observation
import PhotosUI
import SwiftUI

/// State of the Edit Profile form (MVVM). Starts with a copy of the user's details.
@Observable
final class EditProfileViewModel {
    var username: String { didSet { if username != oldValue { usernameError = nil } } }
    var favourites: Set<String>
    var language: AppLanguage

    var usernameError: String?
    var banner: Banner?
    var isSaving = false

    // MARK: Profile picture

    /// The picture already saved in Firestore (nil = initial-letter avatar).
    private let savedPhotoURL: String?
    /// The photo chosen in the photo library. Setting it opens the crop screen.
    var pickerItem: PhotosPickerItem? {
        didSet { if pickerItem != nil { Task { await loadPickedPhoto() } } }
    }
    /// Shown as a sheet while the player moves and scales the new photo.
    var cropping: PhotoCropViewModel?
    /// The cropped 512 × 512 JPEG waiting to be uploaded when Save is tapped.
    private(set) var newPhoto: Data?
    private(set) var isPhotoRemoved = false
    private(set) var isLoadingPhoto = false

    private let uploader: PhotoUploading

    // What the form started with, to know if anything changed.
    private let originalName: String
    private let originalFavourites: Set<String>
    private let originalLanguage: AppLanguage

    /// Shows "Discard changes?" when leaving without saving.
    var isDiscardDialogShown = false

    init(user: User, uploader: PhotoUploading = CloudinaryUploader()) {
        username = user.name
        favourites = Set(user.favouriteCategories)
        let saved = UserDefaults.standard.string(forKey: AppPreferences.languageKey)
        let startLanguage = saved.flatMap(AppLanguage.init(rawValue:)) ?? .english
        language = startLanguage
        savedPhotoURL = user.PFP
        originalName = user.name
        originalFavourites = Set(user.favouriteCategories)
        originalLanguage = startLanguage
        self.uploader = uploader
    }

    var hasChanges: Bool {
        username.trimmingCharacters(in: .whitespaces) != originalName
            || favourites != originalFavourites
            || language != originalLanguage
            || newPhoto != nil
            || isPhotoRemoved
    }

    /// Back / Cancel: leave straight away, or ask first if something was changed.
    /// Returns true when the screen can close now.
    func requestLeave() -> Bool {
        if hasChanges {
            isDiscardDialogShown = true
            return false
        }
        return true
    }

    /// What the avatar on this screen should show right now.
    enum PhotoPreview {
        case new(UIImage)
        case saved(String)
        case none
    }

    var photoPreview: PhotoPreview {
        if let newPhoto, let image = UIImage(data: newPhoto) { return .new(image) }
        if !isPhotoRemoved, let savedPhotoURL { return .saved(savedPhotoURL) }
        return .none
    }

    var hasPhoto: Bool {
        if case .none = photoPreview { return false }
        return true
    }

    /// Reads the chosen photo from the library and opens the crop screen.
    @MainActor
    private func loadPickedPhoto() async {
        guard let item = pickerItem else { return }
        isLoadingPhoto = true
        defer { isLoadingPhoto = false; pickerItem = nil }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                banner = .photoProblem("That photo couldn't be opened. Try another one.")
                return
            }
            cropping = PhotoCropViewModel(image: image)
        } catch {
            banner = .photoProblem("That photo couldn't be opened. Try another one.")
        }
    }

    /// Called by the crop screen's "Use photo" button.
    func useCroppedPhoto(_ jpeg: Data) {
        newPhoto = jpeg
        isPhotoRemoved = false
        cropping = nil
    }

    func removePhoto() {
        newPhoto = nil
        isPhotoRemoved = true
    }

    // MARK: Categories and validation

    func toggle(_ category: String) {
        if favourites.contains(category) {
            favourites.remove(category)
        } else {
            favourites.insert(category)
        }
    }

    @discardableResult
    func validate() -> Bool {
        let name = username.trimmingCharacters(in: .whitespaces)
        if name.isEmpty {
            usernameError = "Enter a username"
        } else if name.count > 30 {
            usernameError = "Use 30 characters or fewer"
        } else {
            usernameError = nil
        }
        banner = usernameError == nil ? nil : .fixFields
        return usernameError == nil
    }

    // MARK: Save

    /// Uploads the new photo (if any), then saves everything. Returns true when the screen can close.
    func save(using session: SessionStore) async -> Bool {
        guard validate(), !isSaving, let user = session.user else { return false }
        isSaving = true
        defer { isSaving = false }

        // The language is a device preference, so it is kept on the phone, not in Firestore.
        UserDefaults.standard.set(language.rawValue, forKey: AppPreferences.languageKey)

        // 1. The photo goes to Cloudinary first; only its web address is saved in Firestore.
        var photoURL = isPhotoRemoved ? nil : savedPhotoURL
        if let newPhoto {
            do {
                photoURL = try await uploader.upload(jpeg: newPhoto, for: user.id).absoluteString
            } catch {
                banner = .photoProblem(error.localizedDescription)
                return false
            }
        }

        // 2. Keep the categories in the same order as the list on screen.
        let ordered = QuizCategory.all.filter(favourites.contains)
        do {
            try await session.updateProfile(name: username.trimmingCharacters(in: .whitespaces),
                                            favouriteCategories: ordered,
                                            photoURL: photoURL)
            return true
        } catch {
            banner = Banner(kind: .error, title: "Couldn't save your changes",
                            message: AuthProblem(error).message)
            return false
        }
    }
}

extension Banner {
    static func photoProblem(_ message: String) -> Banner {
        Banner(kind: .error, title: "Photo not saved", message: message)
    }
}
