import Flutter
import UIKit
import Vision
import VisionKit
import PDFKit

@available(iOS 13.0, *)
public class SwiftFlutterDocScannerPlugin: NSObject, FlutterPlugin, VNDocumentCameraViewControllerDelegate {
   var resultChannel: FlutterResult?
   var presentingController: VNDocumentCameraViewController?
   var currentMethod: String?
   private var sessionWriter: ScannerSessionWriter?
   private var invocation: UUID?
   private var imageSaving = false

   private func begin(_ method: String, result: @escaping FlutterResult) -> Bool {
       guard invocation == nil else {
           result(FlutterError(code: "SCAN_BUSY", message: "Scanner is already active", details: nil))
           return false
       }
       let token = UUID()
       invocation = token
       imageSaving = false
       currentMethod = method
       resultChannel = { [weak self] value in
           guard let self = self, self.invocation == token else { return }
           self.invocation = nil
           self.resultChannel = nil
           self.sessionWriter = nil
           self.presentingController = nil
           self.currentMethod = nil
           self.imageSaving = false
           result(value)
       }
       if method != "getScannedDocumentAsPdf" {
           do {
               let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
               sessionWriter = try ScannerSessionWriter(base: base)
           } catch {
               resultChannel?(FlutterError(code: "SCAN_SAVE_ERROR", message: "Failed to create scanner session", details: nil))
               return false
           }
       }
       return true
   }

   public static func register(with registrar: FlutterPluginRegistrar) {
       let channel = FlutterMethodChannel(name: "flutter_doc_scanner", binaryMessenger: registrar.messenger())
       let instance = SwiftFlutterDocScannerPlugin()
       registrar.addMethodCallDelegate(instance, channel: channel)
   }

   public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
       guard ["getScanDocuments", "getScannedDocumentAsImages", "getScannedDocumentAsPdf"].contains(call.method) else {
           result(FlutterMethodNotImplemented)
           return
       }
       guard begin(call.method, result: result) else { return }
       guard let presentedVC = UIApplication.shared.keyWindow?.rootViewController else {
           resultChannel?(FlutterError(code: "SCAN_ERROR", message: "Scanner cannot be presented", details: nil))
           return
       }
       if call.method == "getScanDocuments" {
           self.presentingController = VNDocumentCameraViewController()
           self.presentingController!.delegate = self
           presentedVC.present(self.presentingController!, animated: true)
       } else if call.method == "getScannedDocumentAsImages" {
           let arguments = call.arguments as? [String: Any]
           let useAutomaticSinglePictureProcessing =
               (arguments?["useAutomaticSinglePictureProcessing"] as? Bool) ?? false

           if useAutomaticSinglePictureProcessing {
               let scanToken = self.invocation
               // New fast path: capture one picture and return immediately without review UI.
               let controller = AutoScanViewController()
               controller.modalPresentationStyle = .fullScreen
               controller.onImageCaptured = { [weak self] image in
                   guard let self = self, self.invocation == scanToken, !self.imageSaving, let writer = self.sessionWriter else { return }
                   self.imageSaving = true
                   let token = self.invocation
                   DispatchQueue.global(qos: .userInitiated).async {
                       do {
                           let path = try self.saveSingleImage(image: image, writer: writer)
                           DispatchQueue.main.async {
                               if self.invocation == token { self.resultChannel?([path]) }
                           }
                       } catch {
                           DispatchQueue.main.async {
                               if self.invocation == token { self.resultChannel?(FlutterError(code: "SCAN_SAVE_ERROR", message: "Failed to save captured image", details: nil)) }
                           }
                       }
                   }
               }
               controller.onCancel = { [weak self] in
                   if self?.invocation == scanToken && self?.imageSaving == false { self?.resultChannel?(nil) }
               }
               controller.onError = { [weak self] error in
                   if self?.invocation == scanToken && self?.imageSaving == false { self?.resultChannel?(FlutterError(code: "SCAN_ERROR", message: "Failed to scan documents", details: error.localizedDescription)) }
               }
               presentedVC.present(controller, animated: true)
           } else {
               self.presentingController = VNDocumentCameraViewController()
               self.presentingController!.delegate = self
               presentedVC.present(self.presentingController!, animated: true)
           }
       } else if call.method == "getScannedDocumentAsPdf" {
           self.presentingController = VNDocumentCameraViewController()
           self.presentingController!.delegate = self
           presentedVC.present(self.presentingController!, animated: true)
       } else {
           result(FlutterMethodNotImplemented)
           return
       }
   }

   func getDocumentsDirectory() -> URL {
       let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
       let documentsDirectory = paths[0]
       return documentsDirectory
   }

   private func saveSingleImage(image: UIImage, writer: ScannerSessionWriter) throws -> String {
       guard let data = image.jpegData(compressionQuality: 0.78) else { throw ScannerSessionWriter.SessionError.invalidData }
       let name = UUID().uuidString.lowercased() + ".jpg"
       try writer.prepare([name])
       return try writer.write(data, name: name)
   }

   public func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
       guard controller === presentingController, invocation != nil else { return }
       if currentMethod == "getScanDocuments" {
           saveScannedImages(scan: scan) // Uses existing logic
       } else if currentMethod == "getScannedDocumentAsImages" {
           saveScannedImages(scan: scan)
       } else if currentMethod == "getScannedDocumentAsPdf" {
           saveScannedPdf(scan: scan)
       }
       controller.dismiss(animated: true)
   }

   private func saveScannedImages(scan: VNDocumentCameraScan) {
       guard !imageSaving, let writer = sessionWriter else { return }
       imageSaving = true
       do {
           let names = (0..<scan.pageCount).map { _ in UUID().uuidString.lowercased() + ".png" }
           try writer.prepare(names)
           var paths: [String] = []
           for (index, name) in names.enumerated() {
               guard let data = scan.imageOfPage(at: index).pngData() else { throw ScannerSessionWriter.SessionError.invalidData }
               paths.append(try writer.write(data, name: name))
           }
           resultChannel?(paths)
       } catch {
           resultChannel?(FlutterError(code: "SCAN_SAVE_ERROR", message: "Failed to save scanned images", details: nil))
       }
   }

   private func saveScannedPdf(scan: VNDocumentCameraScan) {
       let tempDirPath = getDocumentsDirectory()
       let currentDateTime = Date()
       let df = DateFormatter()
       df.dateFormat = "yyyyMMdd-HHmmss"
       let formattedDate = df.string(from: currentDateTime)
       let pdfFilePath = tempDirPath.appendingPathComponent("\(formattedDate).pdf")

       let pdfDocument = PDFDocument()
       for i in 0 ..< scan.pageCount {
           let pageImage = scan.imageOfPage(at: i)
           if let pdfPage = PDFPage(image: pageImage) {
               pdfDocument.insert(pdfPage, at: pdfDocument.pageCount)
           }
       }

       do {
           try pdfDocument.write(to: pdfFilePath)
           resultChannel?(pdfFilePath.path)
       } catch {
           resultChannel?(FlutterError(code: "PDF_CREATION_ERROR", message: "Failed to create PDF", details: error.localizedDescription))
       }
   }

   public func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
       guard controller === presentingController, invocation != nil else { return }
       resultChannel?(nil)
       controller.dismiss(animated: true)
   }

   public func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
       guard controller === presentingController, invocation != nil else { return }
       resultChannel?(FlutterError(code: "SCAN_ERROR", message: "Failed to scan documents", details: error.localizedDescription))
       controller.dismiss(animated: true)
   }
}


// import Flutter
// import UIKit
// import Vision
// import VisionKit
//
// @available(iOS 13.0, *)
// public class SwiftFlutterDocScannerPlugin: NSObject, FlutterPlugin, VNDocumentCameraViewControllerDelegate {
//    var resultChannel :FlutterResult?
//    var presentingController: VNDocumentCameraViewController?
//
//   public static func register(with registrar: FlutterPluginRegistrar) {
//     let channel = FlutterMethodChannel(name: "flutter_doc_scanner", binaryMessenger: registrar.messenger())
//     let instance = SwiftFlutterDocScannerPlugin()
//     registrar.addMethodCallDelegate(instance, channel: channel)
//   }
//
//   public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
//     if call.method == "getScanDocuments" {
//             let presentedVC: UIViewController? = UIApplication.shared.keyWindow?.rootViewController
//             self.resultChannel = result
//             self.presentingController = VNDocumentCameraViewController()
//             self.presentingController!.delegate = self
//             presentedVC?.present(self.presentingController!, animated: true)
//            } else {
//             result(FlutterMethodNotImplemented)
//             return
//        }
//   }
//
//
//     func getDocumentsDirectory() -> URL {
//         let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
//         let documentsDirectory = paths[0]
//         return documentsDirectory
//     }
//
//     public func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
//         let tempDirPath = self.getDocumentsDirectory()
//         let currentDateTime = Date()
//         let df = DateFormatter()
//         df.dateFormat = "yyyyMMdd-HHmmss"
//         let formattedDate = df.string(from: currentDateTime)
//         var filenames: [String] = []
//         for i in 0 ... scan.pageCount - 1 {
//             let page = scan.imageOfPage(at: i)
//             let url = tempDirPath.appendingPathComponent(formattedDate + "-\(i).png")
//             try? page.pngData()?.write(to: url)
//             filenames.append(url.path)
//         }
//         resultChannel?(filenames)
//         presentingController?.dismiss(animated: true)
//     }
//
//     public func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
//         resultChannel?(nil)
//         presentingController?.dismiss(animated: true)
//     }
//
//     public func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
//         resultChannel?(nil)
//         presentingController?.dismiss(animated: true)
//     }
// }
