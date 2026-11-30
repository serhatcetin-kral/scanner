
import Flutter
import UIKit
import Darwin

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

  private var cropChannel: FlutterMethodChannel?
  private var cropInProgress = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(
      application,
      didFinishLaunchingWithOptions: launchOptions
    )
  }

  func didInitializeImplicitFlutterEngine(
    _ engineBridge: FlutterImplicitEngineBridge
  ) {
    GeneratedPluginRegistrant.register(
      with: engineBridge.pluginRegistry
    )

    let identityChannel = FlutterMethodChannel(
      name: "document_scanner/file_identity",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    identityChannel.setMethodCallHandler { call, result in
      guard call.method == "identity", let path = call.arguments as? String, !path.isEmpty else {
        result(FlutterMethodNotImplemented)
        return
      }
      var info = stat()
      guard lstat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
        result(FlutterError(code: "INVALID_FILE", message: "File identity unavailable", details: nil))
        return
      }
      result(["device": Int64(info.st_dev), "inode": String(info.st_ino), "links": Int64(info.st_nlink)])
    }

    let channel = FlutterMethodChannel(
      name: "document_scanner/native_crop",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    cropChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "cropImage" else {
        result(FlutterMethodNotImplemented)
        return
      }

      guard let arguments = call.arguments as? [String: Any],
            let imagePath = arguments["path"] as? String,
            !imagePath.isEmpty else {
        result(FlutterError(
          code: "INVALID_ARGUMENT",
          message: "Image path is missing.",
          details: nil
        ))
        return
      }

      DispatchQueue.main.async {
        self?.openNativeCrop(
          imagePath: imagePath,
          result: result
        )
      }
    }
  }

  private func openNativeCrop(
    imagePath: String,
    result: @escaping FlutterResult
  ) {
    guard !cropInProgress else {
      result(FlutterError(
        code: "CROP_BUSY",
        message: "A crop editor is already open.",
        details: nil
      ))
      return
    }

    guard let image = UIImage(contentsOfFile: imagePath) else {
      result(FlutterError(
        code: "IMAGE_NOT_FOUND",
        message: "Unable to load the selected image.",
        details: nil
      ))
      return
    }

    guard let presenter = activeViewController() else {
      result(FlutterError(
        code: "NO_VIEW_CONTROLLER",
        message: "Unable to open the crop editor.",
        details: nil
      ))
      return
    }


      cropInProgress = true
      print("NATIVE CROP: Opening editor")

      let editor = DocumentCropViewController(image: image)



  editor.onCancel = { [weak self, weak editor] in
    guard let editor = editor else {
      self?.cropInProgress = false
      result(nil)
      return
    }

    editor.dismiss(animated: true) {
      self?.cropInProgress = false
        print("NATIVE CROP: Cancel completed, busy flag reset")
      result(nil)
    }
  }

   editor.onApply = { [weak self, weak editor] croppedImage in
     guard let editor = editor else {
       self?.cropInProgress = false
       result(FlutterError(
         code: "CROP_FAILED",
         message: "Crop editor is no longer available.",
         details: nil
       ))
       return
     }
      guard let data = croppedImage.jpegData(
        compressionQuality: 0.95
      ) else {
        editor.dismiss(animated: true) {
          self?.cropInProgress = false
          result(FlutterError(
            code: "EXPORT_FAILED",
            message: "Unable to encode cropped image.",
            details: nil
          ))
        }
        return
      }

      let outputURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(
          "native_crop_\(UUID().uuidString).jpg"
        )

      do {
        try data.write(to: outputURL, options: .atomic)

          editor.dismiss(animated: true) {
            self?.cropInProgress = false
            print("NATIVE CROP: Apply completed, busy flag reset")
            result(outputURL.path)
          }
      } catch {
        editor.dismiss(animated: true) {
          self?.cropInProgress = false
          result(FlutterError(
            code: "EXPORT_FAILED",
            message: error.localizedDescription,
            details: nil
          ))
        }
      }
    }

    editor.modalPresentationStyle = .fullScreen

    print("NATIVE CROP: Presenter = \(type(of: presenter))")
    print("NATIVE CROP: Presenter already presenting = \(String(describing: presenter.presentedViewController))")

    presenter.present(editor, animated: true) {
      print("NATIVE CROP: Editor presentation completed")
    }
  }

  private func activeViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }

    let activeScene = scenes.first {
      $0.activationState == .foregroundActive
    } ?? scenes.first

    guard let root = activeScene?
      .windows
      .first(where: { $0.isKeyWindow })?
      .rootViewController else {
      return nil
    }

    var presenter = root

    while let presented = presenter.presentedViewController {
      presenter = presented
    }

    return presenter
  }
}
