import CoreAudio
import Foundation

/// A tap, the private aggregate device that reads it, and the audio routine.
/// Used only on the queue of `TapEngine`.
final class TapChain {
    struct Failure: Error {
        let status: OSStatus
    }

    /// The processes of the app it was made for.
    var processes: [AudioObjectID] = []
    /// Whether the original sound is silenced and the copy played instead.
    let silences: Bool

    private var tap = AudioObjectID(0)
    private var device = AudioObjectID(0)
    private var procedure: AudioDeviceIOProcID?
    private var isRunning = false
    private let state = UnsafeMutablePointer<RenderState>.allocate(capacity: 1)
    private let signal: DispatchSourceUserDataAdd

    var hasHeard: Bool { state.pointee.heard }

    /// `gain` is where the copy goes. A chain that does not silence plays nothing.
    init(description: CATapDescription, output: AudioObjectID, silences: Bool, gain: Float) throws {
        self.silences = silences
        signal = DispatchSource.makeUserDataAddSource()
        state.initialize(to: RenderState(signal: signal))
        state.pointee.plays = silences
        state.pointee.target = gain
        // Starts at the normal volume and goes to the chosen one, without a click.
        state.pointee.current = 1
        signal.resume()
        do {
            try build(description, output: output)
        } catch {
            destroy()
            throw error
        }
    }

    private func build(_ description: CATapDescription, output: AudioObjectID) throws {
        description.name = "Palma"
        description.isPrivate = true
        description.muteBehavior = silences ? .mutedWhenTapped : .unmuted
        try check(AudioHardwareCreateProcessTap(description, &tap))

        guard let format = TapEngine.value(tap, kAudioTapPropertyFormat, AudioStreamBasicDescription()),
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0, format.mBitsPerChannel == 32 else {
            throw Failure(status: kAudioDeviceUnsupportedFormatError)
        }
        let isSplit = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0
        state.pointee.tapBuffers = isSplit ? Int(format.mChannelsPerFrame) : 1

        let uid = try uid(of: output)
        let composition: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Palma",
            kAudioAggregateDeviceUIDKey: "app.palma.Palma.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceMainSubDeviceKey: uid,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid]],
            // The tap follows the clock and the sample rate of the output.
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true,
            ] as [String: Any]],
        ]
        try check(AudioHardwareCreateAggregateDevice(composition as CFDictionary, &device))

        let rate = TapEngine.value(device, kAudioDevicePropertyNominalSampleRate, Float64(0)) ?? 0
        // About 20 ms to get close to a new gain.
        state.pointee.step = Float(1 / (0.02 * (rate > 0 ? rate : 48_000)))
        if let pair = TapEngine.value(output, kAudioDevicePropertyPreferredChannelsForStereo,
                                      (UInt32(1), UInt32(2)), scope: kAudioObjectPropertyScopeOutput) {
            state.pointee.left = max(Int(pair.0) - 1, 0)
            state.pointee.right = max(Int(pair.1) - 1, 0)
        }

        try check(AudioDeviceCreateIOProcID(device, render, state, &procedure))
        try ignoreDeviceInputs()
    }

    /// The inputs of the output device, such as a microphone of a headset, come before the
    /// tap. They are turned off, so they are never read.
    private func ignoreDeviceInputs() throws {
        let streams = TapEngine.array(device, kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput)
        guard streams.count > 1, let procedure else { return }
        var address = TapEngine.address(kAudioDevicePropertyIOProcStreamUsage, kAudioObjectPropertyScopeInput)
        let flags = MemoryLayout<AudioHardwareIOProcStreamUsage>.offset(of: \.mStreamIsOn)!
        let size = flags + streams.count * MemoryLayout<UInt32>.size
        let usage = UnsafeMutableRawPointer.allocate(
            byteCount: size, alignment: MemoryLayout<AudioHardwareIOProcStreamUsage>.alignment)
        defer { usage.deallocate() }
        usage.storeBytes(of: unsafeBitCast(procedure, to: UnsafeMutableRawPointer.self),
                         as: UnsafeMutableRawPointer.self)
        usage.storeBytes(of: UInt32(streams.count), toByteOffset: MemoryLayout<UnsafeMutableRawPointer>.size,
                         as: UInt32.self)
        for index in streams.indices {
            usage.storeBytes(of: UInt32(index == streams.count - 1 ? 1 : 0),
                             toByteOffset: flags + index * MemoryLayout<UInt32>.size, as: UInt32.self)
        }
        try check(AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(size), usage))
    }

    private func uid(of device: AudioObjectID) throws -> String {
        var address = TapEngine.address(kAudioDevicePropertyDeviceUID)
        var uid: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        try check(AudioObjectGetPropertyData(device, &address, 0, nil, &size, &uid))
        guard let uid else { throw Failure(status: kAudioHardwareBadDeviceError) }
        return uid.takeRetainedValue() as String
    }

    /// Calls `action` once, when the first sound that is not silence arrives.
    func onHeard(_ queue: DispatchQueue, _ action: @escaping () -> Void) {
        signal.setEventHandler { queue.async(execute: action) }
    }

    func setGain(_ gain: Float) {
        state.pointee.target = gain
    }

    func setRunning(_ running: Bool) throws {
        guard running != isRunning, let procedure else { return }
        if running {
            try check(AudioDeviceStart(device, procedure))
        } else {
            AudioDeviceStop(device, procedure)
        }
        isRunning = running
    }

    func destroy() {
        if let procedure {
            if isRunning { AudioDeviceStop(device, procedure) }
            AudioDeviceDestroyIOProcID(device, procedure)
        }
        procedure = nil
        isRunning = false
        if device != 0 { AudioHardwareDestroyAggregateDevice(device) }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
        device = 0
        tap = 0
        signal.cancel()
    }

    deinit {
        // `destroy` has stopped the audio routine, the only other user of the state.
        state.deinitialize(count: 1)
        state.deallocate()
    }

    private func check(_ status: OSStatus) throws {
        if status != noErr { throw Failure(status: status) }
    }
}

/// What the audio routine reads and writes. The queue only changes `target` while the
/// routine runs: an aligned 32 bit value, read whole on Apple Silicon and Intel.
private struct RenderState {
    let signal: DispatchSourceUserDataAdd
    var target: Float = 1
    var current: Float = 1
    var step: Float = 0.001
    var plays = false
    var heard = false
    var tapBuffers = 1
    var left = 0
    var right = 1
}

/// The audio routine. Here nothing allocates, locks or uses Swift concurrency.
private let render: AudioDeviceIOProc = { _, _, input, _, output, _, client in
    guard let client else { return noErr }
    let state = client.assumingMemoryBound(to: RenderState.self)
    let outputs = UnsafeMutableAudioBufferListPointer(output)
    var index = 0
    while index < outputs.count {
        if let data = outputs[index].mData { memset(data, 0, Int(outputs[index].mDataByteSize)) }
        index += 1
    }

    let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
    // The tap is in the last buffers: one if interleaved, one for each channel if not.
    let first = inputs.count - state.pointee.tapBuffers
    guard first >= 0, let leftData = inputs[first].mData else { return noErr }
    let isSplit = state.pointee.tapBuffers > 1
    let stride = isSplit ? 1 : max(Int(inputs[first].mNumberChannels), 1)
    let frames = Int(inputs[first].mDataByteSize) / (MemoryLayout<Float>.size * stride)
    let left = leftData.assumingMemoryBound(to: Float.self)
    var right = left
    if isSplit {
        if let data = inputs[first + 1].mData { right = data.assumingMemoryBound(to: Float.self) }
    } else if stride > 1 {
        right = left + 1
    }

    if !state.pointee.heard {
        var frame = 0
        while frame < frames {
            if left[frame * stride] != 0 || right[frame * stride] != 0 {
                state.pointee.heard = true
                state.pointee.signal.add(data: 1)
                break
            }
            frame += 1
        }
    }
    guard state.pointee.plays else { return noErr }

    var channelCount = 0
    index = 0
    while index < outputs.count {
        channelCount += Int(outputs[index].mNumberChannels)
        index += 1
    }

    let target = state.pointee.target
    let step = state.pointee.step
    let start = state.pointee.current
    var end = start
    var channel = 0
    index = 0
    while index < outputs.count {
        let width = Int(outputs[index].mNumberChannels)
        if let data = outputs[index].mData, width > 0 {
            let samples = data.assumingMemoryBound(to: Float.self)
            let capacity = Int(outputs[index].mDataByteSize) / (MemoryLayout<Float>.size * width)
            var offset = 0
            while offset < width {
                let number = channel + offset
                let isLeft = number == state.pointee.left
                let isRight = number == state.pointee.right
                if channelCount == 1 || isLeft || isRight {
                    // The same ramp for every channel.
                    var gain = start
                    var frame = 0
                    while frame < min(frames, capacity) {
                        gain += (target - gain) * step
                        let sample: Float
                        if channelCount == 1 {
                            sample = (left[frame * stride] + right[frame * stride]) * 0.5
                        } else {
                            sample = isLeft ? left[frame * stride] : right[frame * stride]
                        }
                        samples[frame * width + offset] = sample * gain
                        frame += 1
                    }
                    end = gain
                }
                offset += 1
            }
        }
        channel += width
        index += 1
    }
    state.pointee.current = end
    return noErr
}
