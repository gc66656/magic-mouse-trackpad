import CoreGraphics

/// Independent of the gesture classifier: keep sampling even while wheel delivery is blocked.
struct ScrollIntent {
    private var anchor: (MTTouch, MTTouch)?
    private var anchorTime = -Double.infinity
    private var swipeUntil = -Double.infinity
    private var bodyUntil = -Double.infinity
    private var windowStart = -Double.infinity
    private var path = 0.0
    private(set) var blockedUntil = -Double.infinity

    mutating func endPair() {
        anchor = nil
        swipeUntil = -.infinity
        windowStart = -.infinity
        blockedUntil = bodyUntil
    }

    mutating func sample(_ a: MTTouch, _ b: MTTouch, at time: Double) {
        let pair = a.identifier < b.identifier ? (a,b) : (b,a)
        guard let start = anchor, start.0.identifier == pair.0.identifier,
              start.1.identifier == pair.1.identifier, time - anchorTime <= 0.075 else {
            anchor = pair
            anchorTime = time
            swipeUntil = -.infinity
            return
        }
        func motion(_ from: MTTouch, _ to: MTTouch) -> CGPoint {
            let p = from.normalized.position, q = to.normalized.position
            return CGPoint(x: Double(q.x - p.x) * 0.72, y: Double(q.y - p.y))
        }
        let u = motion(start.0, pair.0), v = motion(start.1, pair.1)
        let m = hypot(u.x,u.y), n = hypot(v.x,v.y)
        guard min(m,n) >= 0.002, m+n >= 0.014,
              u.x*v.x + u.y*v.y > 0.5*m*n else { return }
        anchor = pair
        anchorTime = time
        swipeUntil = time + 0.050
        blockedUntil = bodyUntil
    }

    mutating func moved(_ delta: CGPoint, at time: Double) -> Bool {
        if time - windowStart > 0.035 {
            windowStart = time
            path = 0
        }
        let distance = hypot(delta.x,delta.y)
        path += distance
        if path >= 4 {
            bodyUntil = time + 0.080
            blockedUntil = bodyUntil
        } else if distance >= 0.75 && time >= swipeUntil {
            blockedUntil = max(blockedUntil, time + 0.080)
        }
        return time < blockedUntil
    }
}
