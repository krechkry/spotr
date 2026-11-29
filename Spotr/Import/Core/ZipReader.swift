import Foundation
import Compression

/// Minimalni cteni ZIP archivu (KMZ je ZIP s KML a fotkami). Bez externich knihoven:
/// projde centralni adresar a rozbali soubory ulozene bez komprese nebo pres deflate.
/// ZIP64 a sifrovani neumi (KMZ je nepouzivaji).
enum ZipReader {
    static func isZip(_ data: Data) -> Bool {
        data.count >= 4 && data.prefix(4).elementsEqual([0x50, 0x4B, 0x03, 0x04])
    }

    /// Vsechny soubory v archivu podle cesty. Slozky a soubory, ktere nejdou rozbalit, preskoci.
    static func entries(_ data: Data) -> [String: Data] {
        let bytes = [UInt8](data)
        guard let end = findEndOfCentralDirectory(bytes) else { return [:] }
        let count = Int(u16(bytes, end + 10))
        var offset = Int(u32(bytes, end + 16))
        var result: [String: Data] = [:]
        for _ in 0..<count {
            guard offset + 46 <= bytes.count, u32(bytes, offset) == 0x02014B50 else { break }
            let flags = u16(bytes, offset + 8)
            let method = u16(bytes, offset + 10)
            let compressedSize = Int(u32(bytes, offset + 20))
            let size = Int(u32(bytes, offset + 24))
            let nameLength = Int(u16(bytes, offset + 28))
            let extraLength = Int(u16(bytes, offset + 30))
            let commentLength = Int(u16(bytes, offset + 32))
            let localOffset = Int(u32(bytes, offset + 42))
            let nameEnd = offset + 46 + nameLength
            guard nameEnd <= bytes.count else { break }
            let nameBytes = Array(bytes[(offset + 46)..<nameEnd])
            // Bit 11 = jmeno v UTF-8, jinak stara kodova stranka (zkusime Latin 1).
            let name = (flags & 0x800 != 0 ? String(bytes: nameBytes, encoding: .utf8) : nil)
                ?? String(bytes: nameBytes, encoding: .utf8)
                ?? String(bytes: nameBytes, encoding: .isoLatin1) ?? ""
            offset = nameEnd + extraLength + commentLength

            guard !name.hasSuffix("/"), flags & 0x1 == 0 else { continue }
            guard let body = localBody(bytes, at: localOffset, compressedSize: compressedSize) else { continue }
            switch method {
            case 0:
                result[name] = Data(body)
            case 8:
                if let inflated = inflate(body, size: size) { result[name] = inflated }
            default:
                continue
            }
        }
        return result
    }

    private static func localBody(_ bytes: [UInt8], at offset: Int, compressedSize: Int) -> ArraySlice<UInt8>? {
        guard offset + 30 <= bytes.count, u32(bytes, offset) == 0x04034B50 else { return nil }
        let nameLength = Int(u16(bytes, offset + 26))
        let extraLength = Int(u16(bytes, offset + 28))
        let start = offset + 30 + nameLength + extraLength
        guard start + compressedSize <= bytes.count else { return nil }
        return bytes[start..<(start + compressedSize)]
    }

    private static func findEndOfCentralDirectory(_ bytes: [UInt8]) -> Int? {
        guard bytes.count >= 22 else { return nil }
        let lowest = max(0, bytes.count - 22 - 65_535)
        var i = bytes.count - 22
        while i >= lowest {
            if u32(bytes, i) == 0x06054B50 { return i }
            i -= 1
        }
        return nil
    }

    /// Deflate bez hlavicky (RFC 1951). `COMPRESSION_ZLIB` v Apple Compression je presne tohle.
    private static func inflate(_ body: ArraySlice<UInt8>, size: Int) -> Data? {
        if size == 0 { return Data() }
        var output = [UInt8](repeating: 0, count: size)
        let written = body.withUnsafeBufferPointer { src in
            output.withUnsafeMutableBufferPointer { dst in
                compression_decode_buffer(dst.baseAddress!, size, src.baseAddress!, body.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { return nil }
        return Data(output)
    }

    private static func u16(_ b: [UInt8], _ i: Int) -> UInt16 {
        UInt16(b[i]) | UInt16(b[i + 1]) << 8
    }

    private static func u32(_ b: [UInt8], _ i: Int) -> UInt32 {
        UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24
    }
}
