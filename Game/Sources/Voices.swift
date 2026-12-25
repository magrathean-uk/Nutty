import simd

/// Gives the animals in the picture their voices. The picture knows where they are and what they do; this
/// passes it on once for each song, start and landing.
struct Voices {
    private var heard: Float?
    private var alarmed = false, left = false
    private var bee: (place: SIMD3<Float>, time: Float)?

    /// Once for every picture, with the clock of the wood.
    @MainActor
    mutating func follow(_ render: Renderer, _ audio: WoodlandAudio, at time: Float) {
        defer {heard = time}
        if let bird = render.robin.singer {
            if bird.alarm == nil {
                (alarmed,left) = (false,false)
                // After a pause it does not make up for what it has not sung.
                if let heard, time > heard, time-heard < 0.5 {
                    for one in Robin.phrases(bird.seed,from:heard,to:time) {
                        audio.sing(at:bird.place,phrase:Int(one.start*8),lasting:one.length)
                    }
                }
            } else if !alarmed {
                alarmed = true
                audio.hush()
            }
            if bird.flight != nil && !left {
                left = true
                audio.takeOff(at:bird.place)
            }
        }
        if let place = render.bee.place {
            let speed = bee.map {time > $0.time ? min(6,simd_distance(place,$0.place)/(time-$0.time)) : 0} ?? 0
            // At rest on a blossom its wings are still.
            audio.bee(at:place,speed:speed < 0.05 ? 0 : speed)
            bee = (place,time)
        } else if bee != nil {
            audio.bee(at:nil)
            bee = nil
        }
    }
}
