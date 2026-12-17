import AppKit

@main
struct CenterSmoke {
    @MainActor static func main() {
        let cases = [CGSize(width: 130, height: 130), CGSize(width: 268, height: 268),
                     CGSize(width: 720, height: 720), CGSize(width: 420,height: 235)]
        var tested = 0
        var maxError: CGFloat = 0
        for size in cases {
            for tiltStep in -72...72 {
                let tilt = Double(tiltStep) * Double.pi / 36
                for rotationStep in 0...48 {
                    let rotation = Double(rotationStep) * Double.pi / 24
                    for flipped in [true, false] {
                        let path = projectedClockPath(size: size, yaw: rotation, pitch: tilt, flipped: flipped)
                        let bounds = path.boundingBoxOfPath
                        let ex = abs(bounds.midX - size.width / 2)
                        let ey = abs(bounds.midY - size.height / 2)
                        maxError = max(maxError, ex, ey)
                        precondition(ex < 0.000001 && ey < 0.000001)
                        precondition(CGRect(origin: .zero, size: size).contains(bounds))
                        precondition(path.contains(CGPoint(x: size.width / 2, y: size.height / 2)))
                        tested += 1
                    }
                }
            }
        }
        print("PASS \(tested) native mask/hit silhouettes; max center error \(maxError) pt; all within window, center accepts hit")
    }
}
