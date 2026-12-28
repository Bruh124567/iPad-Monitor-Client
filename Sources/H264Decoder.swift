import CoreMedia
import CoreVideo
import Foundation
import VideoToolbox

/// Turns the PC's H.264 messages into pictures. Not thread-safe: use it from one queue only.
/// `decode` returns once the picture is done, so when the iPad can't keep up, the wait reaches the PC
/// through the socket instead of building a backlog here.
final class H264Decoder {
    private var format: CMVideoFormatDescription?
    private var parameterSets: [Data] = []
    private var session: VTDecompressionSession?

    /// Decodes one message. Returns false when the stream can't continue without a new keyframe: nothing
    /// was decoded yet, or decoding failed. Pictures are then skipped until a keyframe arrives.
    func decode(annexB: Data, ptsUs: UInt64, onPicture: @escaping (CVPixelBuffer) -> Void) -> Bool {
        let picture = H264Picture(annexB: annexB)
        if picture.isIDR, !picture.sps.isEmpty, !picture.pps.isEmpty {
            guard prepare(parameterSets: picture.sps + picture.pps) else { reset(); return false }
        }
        guard !picture.sample.isEmpty else { return session != nil }
        // `session` only exists after a keyframe, and `reset` removes it after a failure.
        guard let session = session, let format = format,
              let sample = H264Decoder.makeSample(picture.sample, format: format, ptsUs: ptsUs) else {
            reset()
            return false
        }

        var decodeStatus = noErr
        let status = VTDecompressionSessionDecodeFrame(
            session, sampleBuffer: sample, flags: [], infoFlagsOut: nil
        ) { status, _, image, _, _ in
            decodeStatus = status
            if status == noErr, let image = image { onPicture(image) }
        }
        guard status == noErr, decodeStatus == noErr else { reset(); return false }
        return true
    }

    /// Forgets the stream. The next picture that can be decoded is a keyframe.
    func reset() {
        if let session = session { VTDecompressionSessionInvalidate(session) }
        session = nil
        format = nil
        parameterSets = []
    }

    deinit { reset() }

    /// Makes sure `session` matches the parameter sets of a keyframe.
    private func prepare(parameterSets sets: [Data]) -> Bool {
        if session != nil, sets == parameterSets { return true }
        guard let newFormat = H264Decoder.makeFormat(sets) else { return false }
        if let session = session, VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: newFormat) {
            format = newFormat
            parameterSets = sets
            return true
        }
        reset()

        // BGRA so that decoded pictures go through the same Metal pipeline as raw ones.
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey: true,
        ]
        var newSession: VTDecompressionSession?
        let status = VTDecompressionSessionCreate(
            allocator: kCFAllocatorDefault, formatDescription: newFormat, decoderSpecification: nil,
            imageBufferAttributes: attributes as CFDictionary, outputCallback: nil,
            decompressionSessionOut: &newSession)
        guard status == noErr, let created = newSession else { return false }
        VTSessionSetProperty(created, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        session = created
        format = newFormat
        parameterSets = sets
        return true
    }

    private static func makeFormat(_ sets: [Data]) -> CMVideoFormatDescription? {
        // The pointers must stay valid for the whole call, so copy the sets into one block.
        let joined = [UInt8](sets.joined())
        let sizes = sets.map { $0.count }
        var format: CMVideoFormatDescription?
        let status = joined.withUnsafeBufferPointer { bytes -> OSStatus in
            guard let base = bytes.baseAddress else { return kCMFormatDescriptionError_InvalidParameter }
            var offset = 0
            let pointers = sizes.map { size -> UnsafePointer<UInt8> in
                defer { offset += size }
                return base + offset
            }
            return CMVideoFormatDescriptionCreateFromH264ParameterSets(
                allocator: kCFAllocatorDefault, parameterSetCount: sets.count, parameterSetPointers: pointers,
                parameterSetSizes: sizes, nalUnitHeaderLength: 4, formatDescriptionOut: &format)
        }
        guard status == noErr, let created = format else { return nil }
        return withDefaultColour(created)
    }

    /// PROTOCOL.md: colour is BT.709 when the stream doesn't say. VideoToolbox would have to guess.
    private static func withDefaultColour(_ format: CMVideoFormatDescription) -> CMVideoFormatDescription {
        guard CMFormatDescriptionGetExtension(format, extensionKey: kCMFormatDescriptionExtension_YCbCrMatrix) == nil,
              var extensions = CMFormatDescriptionGetExtensions(format) as? [CFString: Any] else { return format }
        extensions[kCMFormatDescriptionExtension_ColorPrimaries] = kCMFormatDescriptionColorPrimaries_ITU_R_709_2
        extensions[kCMFormatDescriptionExtension_TransferFunction] = kCMFormatDescriptionTransferFunction_ITU_R_709_2
        extensions[kCMFormatDescriptionExtension_YCbCrMatrix] = kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2
        let size = CMVideoFormatDescriptionGetDimensions(format)
        var tagged: CMVideoFormatDescription?
        let status = CMVideoFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, codecType: kCMVideoCodecType_H264, width: size.width, height: size.height,
            extensions: extensions as CFDictionary, formatDescriptionOut: &tagged)
        return status == noErr ? tagged ?? format : format
    }

    private static func makeSample(_ data: Data, format: CMVideoFormatDescription, ptsUs: UInt64) -> CMSampleBuffer? {
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: data.count,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0, dataLength: data.count,
            flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == noErr, let buffer = block else { return nil }
        let copied = data.withUnsafeBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return kCMBlockBufferBadPointerParameterErr }
            return CMBlockBufferReplaceDataBytes(with: base, blockBuffer: buffer, offsetIntoDestination: 0, dataLength: data.count)
        }
        guard copied == noErr else { return nil }

        var timing = CMSampleTimingInfo(
            duration: .invalid,
            presentationTimeStamp: CMTime(value: CMTimeValue(clamping: ptsUs), timescale: 1_000_000),
            decodeTimeStamp: .invalid)
        var size = data.count
        var sample: CMSampleBuffer?
        let status = CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault, dataBuffer: buffer, formatDescription: format, sampleCount: 1,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 1, sampleSizeArray: &size,
            sampleBufferOut: &sample)
        return status == noErr ? sample : nil
    }
}
