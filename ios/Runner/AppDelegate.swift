import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var photoPicker: PhotoPicker?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "XeraFarmFiles") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "id.irfan.xerafarm/files",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "deviceInfo" {
        var sys = utsname()
        uname(&sys)
        let machine = withUnsafePointer(to: &sys.machine) {
          $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        result([
          "model": machine.isEmpty ? UIDevice.current.model : machine,
          "manufacturer": "Apple",
          "osName": UIDevice.current.systemName,
          "osVersion": UIDevice.current.systemVersion,
          "osDetail": UIDevice.current.model,
          "appVersion": "\(version)+\(build)",
        ])
        return
      }
      if call.method == "openUrl" {
        let args = call.arguments as? [String: Any]
        if let urlString = args?["url"] as? String, let url = URL(string: urlString) {
          UIApplication.shared.open(url)
          result(true)
        } else {
          result(FlutterError(code: "bad_url", message: "Tautan tidak valid", details: nil))
        }
        return
      }
      guard call.method == "pickImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      let source: UIImagePickerController.SourceType =
        (args?["source"] as? String) == "kamera" ? .camera : .photoLibrary
      guard UIImagePickerController.isSourceTypeAvailable(source) else {
        result(FlutterError(code: "unavailable", message: "Sumber foto tidak tersedia", details: nil))
        return
      }
      guard let root = UIApplication.shared.windows.first(where: { $0.isKeyWindow })?
        .rootViewController
      else {
        result(FlutterError(code: "no_window", message: "Jendela aplikasi tidak ditemukan", details: nil))
        return
      }
      let picker = PhotoPicker()
      self?.photoPicker = picker
      picker.present(from: root, source: source) { base64 in
        result(base64)
        self?.photoPicker = nil
      }
    }
  }
}

final class PhotoPicker: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
  private var completion: ((String?) -> Void)?

  func present(
    from root: UIViewController,
    source: UIImagePickerController.SourceType,
    completion: @escaping (String?) -> Void
  ) {
    self.completion = completion
    let picker = UIImagePickerController()
    picker.sourceType = source
    picker.delegate = self
    picker.allowsEditing = true
    root.present(picker, animated: true)
  }

  func imagePickerController(
    _ picker: UIImagePickerController,
    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
  ) {
    let image = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage)
    picker.dismiss(animated: true)
    guard let image = image else {
      completion?(nil)
      return
    }
    let maxSide: CGFloat = 512
    let scale = min(1, maxSide / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let renderer = UIGraphicsImageRenderer(size: size)
    let resized = renderer.image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    completion?(resized.jpegData(compressionQuality: 0.85)?.base64EncodedString())
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true)
    completion?(nil)
  }
}
