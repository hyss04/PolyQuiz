//
//  PhotoUploadService.swift
//  PolyQuiz
//
//  Feature 2: Player Profile and Progress History — Yusuf (202305253)
//  Uploads profile pictures. The brief allows Cloudinary for media; the picture's web address
//  is then saved in Firestore (users/{uid}.PFP).
//

import Foundation

/// Anything that can upload a profile picture and return its web address.
/// The ViewModel only knows this protocol, so the storage service can change without
/// touching the screens (and previews can use a fake one).
protocol PhotoUploading {
    func upload(jpeg: Data, for uid: String) async throws -> URL
}

/// Cloudinary account details. These two values are public (they appear in every image URL);
/// the API secret is NOT needed because the upload preset is "unsigned", and it must never
/// be put in the app.
enum CloudinaryConfig {
    static let cloudName = "hbiaylul"        // from the Cloudinary dashboard
    static let uploadPreset = "ml_default"   // must be set to "Unsigned" in Cloudinary

    static var isSetUp: Bool { !cloudName.isEmpty && !uploadPreset.isEmpty }
}

/// What can go wrong, in words the user understands.
enum PhotoUploadError: LocalizedError {
    case notSetUp
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .notSetUp: "Photo uploads aren't set up yet."
        case .server(let message): message
        case .badResponse: "The photo couldn't be uploaded. Try again."
        }
    }
}

/// Uploads to Cloudinary with one HTTP request (no SDK): a multipart form with the image,
/// the unsigned preset and a public id, sent to /image/upload.
struct CloudinaryUploader: PhotoUploading {
    var session: URLSession = .shared

    /// Sends the photo to Cloudinary and returns its address.
    func upload(jpeg: Data, for uid: String) async throws -> URL {
        guard CloudinaryConfig.isSetUp,
              let endpoint = URL(string: "https://api.cloudinary.com/v1_1/\(CloudinaryConfig.cloudName)/image/upload")
        else { throw PhotoUploadError.notSetUp }

        var form = MultipartForm()
        form.addField("upload_preset", CloudinaryConfig.uploadPreset)
        // One file per user name + time, so a new picture never shows an old cached one.
        form.addField("public_id", "\(uid)_\(Int(Date.now.timeIntervalSince1970))")
        form.addFile("file", fileName: "avatar.jpg", mimeType: "image/jpeg", data: jpeg)

        var request = URLRequest(url: endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.upload(for: request, from: form.body)
        let reply = try? JSONDecoder().decode(Reply.self, from: data)

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw reply?.error.map { PhotoUploadError.server($0.message) } ?? PhotoUploadError.badResponse
        }
        guard let address = reply?.secureURL, let url = URL(string: address) else {
            throw PhotoUploadError.badResponse
        }
        return url
    }

    /// The parts of Cloudinary's JSON reply the app needs.
    private struct Reply: Decodable {
        /// Cloudinary's error message.
        struct Problem: Decodable { let message: String }
        let secureURL: String?
        let error: Problem?

        /// The names Cloudinary uses.
        enum CodingKeys: String, CodingKey {
            case secureURL = "secure_url"
            case error
        }
    }
}

/// Builds a multipart/form-data body (the format web forms use to send files).
private struct MultipartForm {
    private let boundary = "PolyQuiz-\(UUID().uuidString)"
    private(set) var body = Data()

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }

    mutating func addField(_ name: String, _ value: String) {
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
        body.append("\(value)\r\n")
    }

    mutating func addFile(_ name: String, fileName: String, mimeType: String, data: Data) {
        body.append("--\(boundary)\r\n")
        body.append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(fileName)\"\r\n")
        body.append("Content-Type: \(mimeType)\r\n\r\n")
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n")
    }
}

private extension Data {
    mutating func append(_ text: String) {
        append(Data(text.utf8))
    }
}

/// Asks Cloudinary for a small square version of the picture (cropped around the face),
/// so the app downloads ~20 KB instead of the full upload.
/// https://res.cloudinary.com/<cloud>/image/upload/v1/abc.jpg → …/upload/c_fill,g_face,w_300,h_300/v1/abc.jpg
func avatarURL(_ address: String?, size: Int = 300) -> URL? {
    guard let address, !address.isEmpty else { return nil }
    guard address.contains("res.cloudinary.com"), address.contains("/image/upload/") else {
        return URL(string: address)
    }
    let resized = address.replacingOccurrences(
        of: "/image/upload/",
        with: "/image/upload/c_fill,g_face,w_\(size),h_\(size),q_auto,f_auto/")
    return URL(string: resized)
}
