import Foundation

// Signed 128-bit helpers for exact Score arithmetic on macOS 14, where Int128 is unavailable.
struct WideInt: Comparable, Equatable {
    var high: Int64
    var low: UInt64

    init(_ value: Int64) {
        high = value < 0 ? -1 : 0
        low = UInt64(bitPattern: value)
    }

    init(high: Int64, low: UInt64) {
        self.high = high
        self.low = low
    }

    static func multiply(_ a: Int64, _ b: Int64) -> WideInt {
        let product = a.multipliedFullWidth(by: b)
        return WideInt(high: product.high, low: product.low)
    }

    static func + (a: WideInt, b: WideInt) -> WideInt {
        let (low, overflow) = a.low.addingReportingOverflow(b.low)
        return WideInt(high: a.high + b.high + (overflow ? 1 : 0), low: low)
    }

    static func - (a: WideInt, b: WideInt) -> WideInt {
        a + (-b)
    }

    static prefix func - (value: WideInt) -> WideInt {
        let low = ~value.low &+ 1
        let high = ~value.high + (low == 0 ? 1 : 0)
        return WideInt(high: high, low: low)
    }

    var isNegative: Bool { high < 0 }

    var magnitude: WideUInt {
        if !isNegative { return WideUInt(high: UInt64(high), low: low) }
        let inverted = -self
        return WideUInt(high: UInt64(bitPattern: inverted.high), low: inverted.low)
    }

    static func < (a: WideInt, b: WideInt) -> Bool {
        a.high == b.high ? a.low < b.low : a.high < b.high
    }

    var int64: Int64? {
        if high == 0 && low <= UInt64(Int64.max) { return Int64(low) }
        if high == -1 && low >= UInt64(bitPattern: Int64.min) { return Int64(bitPattern: low) }
        return nil
    }
}

struct WideUInt: Comparable, Equatable {
    var high: UInt64
    var low: UInt64

    init(high: UInt64, low: UInt64) {
        self.high = high
        self.low = low
    }

    init(_ value: UInt64) {
        high = 0
        low = value
    }

    static func < (a: WideUInt, b: WideUInt) -> Bool {
        a.high == b.high ? a.low < b.low : a.high < b.high
    }

    static func + (a: WideUInt, b: WideUInt) -> WideUInt {
        let (low, overflow) = a.low.addingReportingOverflow(b.low)
        return WideUInt(high: a.high + b.high + (overflow ? 1 : 0), low: low)
    }

    static func - (a: WideUInt, b: WideUInt) -> WideUInt {
        let (low, overflow) = a.low.subtractingReportingOverflow(b.low)
        return WideUInt(high: a.high - b.high - (overflow ? 1 : 0), low: low)
    }

    static func * (a: WideUInt, b: UInt64) -> WideUInt {
        let lowProduct = a.low.multipliedFullWidth(by: b)
        let highProduct = a.high.multipliedFullWidth(by: b)
        return WideUInt(high: highProduct.low + lowProduct.high, low: lowProduct.low)
    }

    func quotientAndRemainder(dividingBy divisor: WideUInt) -> (WideUInt, WideUInt) {
        precondition(divisor != WideUInt(0))
        if self < divisor { return (WideUInt(0), self) }
        if divisor.high == 0 && divisor.low != 0 && high == 0 {
            return (WideUInt(low / divisor.low), WideUInt(low % divisor.low))
        }
        var quotient = WideUInt(0)
        var remainder = WideUInt(0)
        for bit in (0..<128).reversed() {
            remainder = remainder.shiftedLeftOne()
            let sourceBit: UInt64
            if bit >= 64 { sourceBit = (high >> (bit - 64)) & 1 }
            else { sourceBit = (low >> bit) & 1 }
            remainder.low |= sourceBit
            if remainder >= divisor {
                remainder = remainder - divisor
                if bit >= 64 { quotient.high |= 1 << (bit - 64) }
                else { quotient.low |= 1 << bit }
            }
        }
        return (quotient, remainder)
    }

    func shiftedLeftOne() -> WideUInt {
        WideUInt(high: (high << 1) | (low >> 63), low: low << 1)
    }

    static func gcd(_ a: WideUInt, _ b: WideUInt) -> WideUInt {
        var x = a, y = b
        while y != WideUInt(0) {
            let remainder = x.quotientAndRemainder(dividingBy: y).1
            x = y
            y = remainder
        }
        return x == WideUInt(0) ? WideUInt(1) : x
    }

    var uint64: UInt64? { high == 0 ? low : nil }

    static func multiplyPositive(_ a: UInt64, _ b: UInt64) -> WideUInt {
        let product = a.multipliedFullWidth(by: b)
        return WideUInt(high: product.high, low: product.low)
    }

    func multiplied(by value: UInt64) -> (high: UInt64, mid: UInt64, low: UInt64) {
        let lowProduct = low.multipliedFullWidth(by: value)
        let highProduct = high.multipliedFullWidth(by: value)
        let (mid, overflow) = lowProduct.high.addingReportingOverflow(highProduct.low)
        return (highProduct.high + (overflow ? 1 : 0), mid, lowProduct.low)
    }
}

func wideLessOrEqual(_ a: (high: UInt64, mid: UInt64, low: UInt64),
                     _ b: (high: UInt64, mid: UInt64, low: UInt64)) -> Bool {
    if a.high != b.high { return a.high < b.high }
    if a.mid != b.mid { return a.mid < b.mid }
    return a.low <= b.low
}
