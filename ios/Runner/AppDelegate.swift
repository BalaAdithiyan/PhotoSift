import Flutter
import UIKit
import Photos
import Vision
import CryptoKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let controller = window?.rootViewController as! FlutterViewController
    FlutterMethodChannel(name: "photosift", binaryMessenger: controller.binaryMessenger)
      .setMethodCallHandler { call, reply in
        if call.method == "trash", let ids = call.arguments as? [String] {
          let items = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
          guard items.count == ids.count else { reply(false); return }
          PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(items)
          }) { success, _ in DispatchQueue.main.async { reply(success) } }
          return
        }
        guard call.method == "inspect", let args = call.arguments as? [String:Any],
              let id = args["id"] as? String, let image = args["image"] as? FlutterStandardTypedData
        else { reply(FlutterMethodNotImplemented); return }
        DispatchQueue.global(qos: .utility).async {
          guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject,
                let resource = PHAssetResource.assetResources(for: asset).first(where: { $0.type == .photo })
          else { DispatchQueue.main.async { reply(nil) }; return }
          let albums = PHAssetCollection.fetchAssetCollectionsContaining(asset, with: .album, options: nil)
          var names = [resource.originalFilename]
          albums.enumerateObjects { album,_,_ in names.append(album.localizedTitle ?? "") }
          let hint = names.joined(separator: " ")
          let request = VNRecognizeTextRequest()
          request.recognitionLevel = .fast
          try? VNImageRequestHandler(data: image.data, options: [:]).perform([request])
          let lines = request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
          let document = lines.count >= 4 && lines.joined().count >= 90
          let options = PHAssetResourceRequestOptions()
          options.isNetworkAccessAllowed = false
          var hash = SHA256()
          var size = 0
          PHAssetResourceManager.default().requestData(for: resource, options: options, dataReceivedHandler: { chunk in
            hash.update(data: chunk)
            size += chunk.count
          }) { error in
            var info: [String:Any] = ["hint": hint, "doc": document, "screen": asset.mediaSubtypes.contains(.photoScreenshot)]
            if error == nil {
              info["sha"] = hash.finalize().map { String(format:"%02x", $0) }.joined()
              info["size"] = size
            }
            DispatchQueue.main.async { reply(info) }
          }
        }
      }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
