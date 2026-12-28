import Foundation

/// One H.264 picture taken out of the Annex-B bytes the PC sends (NAL units separated by start codes),
/// rearranged into the form VideoToolbox wants: parameter sets on the side, and every other NAL unit
/// prefixed with its length as a 4-byte big-endian number.
struct H264Picture {
    private(set) var sps: [Data] = []
    private(set) var pps: [Data] = []
    private(set) var isIDR = false
    private(set) var sample = Data()

    init(annexB: Data) {
        sample.reserveCapacity(annexB.count + 16)
        for range in H264Picture.nalRanges(in: annexB) {
            let nal = annexB[range]
            switch nal[nal.startIndex] & 0x1F {
            case 7: sps.append(Data(nal))
            case 8: pps.append(Data(nal))
            case 9: break   // access unit delimiter: only useful inside an Annex-B stream
            case let type:
                if type == 5 { isIDR = true }
                var length = UInt32(nal.count).bigEndian
                withUnsafeBytes(of: &length) { sample.append(contentsOf: $0) }
                sample.append(nal)
            }
        }
    }

    /// Where each non-empty NAL unit sits in `data`, start codes (00 00 01 or 00 00 00 01) excluded.
    static func nalRanges(in data: Data) -> [Range<Data.Index>] {
        var ranges: [Range<Data.Index>] = []
        let base = data.startIndex
        data.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            var start: Int?

            func finish(at limit: Int) {
                guard let s = start else { return }
                // A NAL unit never ends in a zero byte. Zeros here are padding or belong to the next start code.
                var end = limit
                while end > s && p[end - 1] == 0 { end -= 1 }
                if end > s { ranges.append((base + s)..<(base + end)) }
            }

            var i = 0
            while i + 2 < p.count {
                if p[i + 2] > 1 {
                    i += 3
                } else if p[i] == 0 && p[i + 1] == 0 && p[i + 2] == 1 {
                    finish(at: i)
                    i += 3
                    start = i
                } else {
                    i += 1
                }
            }
            finish(at: p.count)
        }
        return ranges
    }
}
