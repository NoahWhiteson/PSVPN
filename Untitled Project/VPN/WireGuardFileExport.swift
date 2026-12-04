#if os(iOS)
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import zlib

enum WireGuardFileExport {
    private static let confType = UTType(filenameExtension: "conf") ?? .plainText
    private static let zipType = UTType.zip

    struct ConfDocument: Transferable {
        let text: String

        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: confType) { doc in
                Data(doc.text.utf8)
            }
            .suggestedFileName("PSVPN.conf")
        }
    }

    struct ZipDocument: Transferable {
        let data: Data

        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: zipType) { doc in
                doc.data
            }
            .suggestedFileName("PSVPN-wireguard.zip")
        }
    }

    static func zipArchive(confFilename: String, confText: String) -> Data? {
        let fileData = Data(confText.utf8)
        let nameBytes = [UInt8](confFilename.utf8)
        guard !nameBytes.isEmpty else { return nil }

        let crc: UInt32 = fileData.withUnsafeBytes { ptr -> UInt32 in
            guard let base = ptr.baseAddress?.assumingMemoryBound(to: Bytef.self) else { return 0 }
            return UInt32(zlib.crc32(0, base, uInt(fileData.count)))
        }

        var local = Data()
        local.append(contentsOf: [0x50, 0x4b, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00, 0x00, 0x00])
        local.append(contentsOf: littleEndianBytes(crc))
        local.append(contentsOf: littleEndianBytes(UInt32(fileData.count)))
        local.append(contentsOf: littleEndianBytes(UInt32(fileData.count)))
        local.append(contentsOf: littleEndianBytes(UInt16(nameBytes.count)))
        local.append(contentsOf: littleEndianBytes(UInt16(0)))
        local.append(contentsOf: nameBytes)
        local.append(fileData)

        let centralOffset = UInt32(local.count)
        var central = Data()
        central.append(contentsOf: [0x50, 0x4b, 0x01, 0x02, 0x14, 0x00, 0x14, 0x00, 0x00, 0x00, 0x00, 0x00])
        central.append(contentsOf: littleEndianBytes(crc))
        central.append(contentsOf: littleEndianBytes(UInt32(fileData.count)))
        central.append(contentsOf: littleEndianBytes(UInt32(fileData.count)))
        central.append(contentsOf: littleEndianBytes(UInt16(nameBytes.count)))
        central.append(contentsOf: littleEndianBytes(UInt16(0)))
        central.append(contentsOf: littleEndianBytes(UInt16(0)))
        central.append(contentsOf: littleEndianBytes(UInt16(0)))
        central.append(contentsOf: littleEndianBytes(UInt16(0)))
        central.append(contentsOf: littleEndianBytes(UInt32(0)))
        central.append(contentsOf: littleEndianBytes(centralOffset))
        central.append(contentsOf: nameBytes)

        var end = Data()
        end.append(contentsOf: [0x50, 0x4b, 0x05, 0x06, 0x00, 0x00, 0x00, 0x00])
        end.append(contentsOf: littleEndianBytes(UInt16(1)))
        end.append(contentsOf: littleEndianBytes(UInt16(1)))
        end.append(contentsOf: littleEndianBytes(UInt32(central.count)))
        end.append(contentsOf: littleEndianBytes(centralOffset))
        end.append(contentsOf: littleEndianBytes(UInt16(0)))

        var zip = Data()
        zip.append(local)
        zip.append(central)
        zip.append(end)
        return zip
    }

    private static func littleEndianBytes(_ value: UInt16) -> [UInt8] {
        [UInt8(value & 0xff), UInt8((value >> 8) & 0xff)]
    }

    private static func littleEndianBytes(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xff),
            UInt8((value >> 8) & 0xff),
            UInt8((value >> 16) & 0xff),
            UInt8((value >> 24) & 0xff),
        ]
    }

    static func exportButtons(for wgQuick: String) -> some View {
        let conf = WireGuardExport.wireGuardQRString(from: wgQuick)
        let valid = WgQuickConfig.isWireGuardImportable(conf)
        return Group {
            if valid {
                ShareLink(item: ConfDocument(text: conf)) {
                    Label("Export .conf (WireGuard → from file)", systemImage: "doc")
                }
                if let zip = zipArchive(confFilename: "PSVPN.conf", confText: conf) {
                    ShareLink(item: ZipDocument(data: zip)) {
                        Label("Export .zip (WireGuard → from archive)", systemImage: "doc.zipper")
                    }
                }
            }
        }
    }
}
#endif