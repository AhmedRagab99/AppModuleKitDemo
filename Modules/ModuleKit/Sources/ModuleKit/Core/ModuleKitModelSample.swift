import Foundation

/// Whether values of one module's copy of a model can be read as another module's copy.
public enum ModuleKitCompatibility: Equatable, Sendable {
    case compatible
    /// A value of the sender's type cannot be read as the receiver's (the reason names the field).
    case incompatible(String)
    /// No placeholder value of the sender's type could be built (an enum with associated
    /// values or a raw-value enum that is not `CaseIterable`), so nothing was compared.
    case unchecked(String)
}

/// Compares two copies of a contract model without real data: it builds a placeholder
/// value of the sender's type, encodes it, and decodes the receiver's type from it.
///
/// Placeholders set every field, optional ones included, so a receiver that declares a
/// field the sender does not have (or has with another type) is caught.
public enum ModuleKitModelSample {
    public static func compatibility(from source: any ModuleKitModel.Type, to target: any ModuleKitModel.Type) -> ModuleKitCompatibility {
        if ObjectIdentifier(source) == ObjectIdentifier(target) { return .compatible }
        func makeSample<S: ModuleKitModel>(_ type: S.Type) throws -> any ModuleKitModel {
            try make(S.self)
        }
        let sample: any ModuleKitModel
        do {
            sample = try makeSample(source)
        } catch {
            return .unchecked("no placeholder for \(String(reflecting: source)): \(ModuleKitCodableBridge.describe(error))")
        }
        do {
            _ = try ModuleKitCodableBridge.convert(sample, to: target, context: "sample")
            return .compatible
        } catch ModuleKitError.incompatibleModel(_, _, _, let reason) {
            return .incompatible(reason)
        } catch {
            return .incompatible(error.localizedDescription)
        }
    }

    /// A placeholder value of `type` with every field set.
    public static func make<T: Decodable>(_ type: T.Type) throws -> T {
        try SampleDecoder(codingPath: [], depth: 0).sample(T.self)
    }
}

// MARK: - Decoder that invents values

private struct SampleDecoder: Decoder {
    let codingPath: [any CodingKey]
    let depth: Int
    var userInfo: [CodingUserInfoKey: Any] { [:] }

    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        KeyedDecodingContainer(SampleKeyedContainer<Key>(decoder: self))
    }

    func unkeyedContainer() throws -> any UnkeyedDecodingContainer {
        SampleUnkeyedContainer(decoder: self)
    }

    func singleValueContainer() throws -> any SingleValueDecodingContainer {
        SampleSingleValueContainer(decoder: self)
    }

    func child(_ key: any CodingKey) -> SampleDecoder {
        SampleDecoder(codingPath: codingPath + [key], depth: depth + 1)
    }

    func sample<T: Decodable>(_ type: T.Type) throws -> T {
        if let value = Self.placeholder(T.self) { return value }
        guard depth < 16 else {
            throw DecodingError.dataCorrupted(.init(codingPath: codingPath, debugDescription: "\(T.self) nests too deeply"))
        }
        return try T(from: self)
    }

    /// Values for leaf types whose `init(from:)` would reject an invented string or number.
    static func placeholder<T>(_ type: T.Type) -> T? {
        if T.self == String.self { return "sample" as? T }
        if T.self == Bool.self { return true as? T }
        if T.self == Int.self { return 1 as? T }
        if T.self == Double.self { return 1.0 as? T }
        if T.self == Float.self { return Float(1) as? T }
        if T.self == Decimal.self { return Decimal(1) as? T }
        if T.self == Date.self { return Date(timeIntervalSince1970: 0) as? T }
        if T.self == URL.self { return URL(string: "https://example.com") as? T }
        if T.self == UUID.self { return UUID(uuidString: "00000000-0000-0000-0000-000000000001") as? T }
        if let cases = T.self as? any CaseIterable.Type { return firstCase(of: cases) as? T }
        return nil
    }

    private static func firstCase<C: CaseIterable>(of type: C.Type) -> Any? {
        C.allCases.first
    }
}

private struct IndexKey: CodingKey {
    let intValue: Int?
    let stringValue: String
    init(_ index: Int) { intValue = index; stringValue = "Index \(index)" }
    init?(intValue: Int) { self.init(intValue) }
    init?(stringValue: String) { return nil }
}

/// Every key is present: optionals get a value too, so their fields are compared.
private struct SampleKeyedContainer<Key: CodingKey>: KeyedDecodingContainerProtocol {
    let decoder: SampleDecoder
    var codingPath: [any CodingKey] { decoder.codingPath }
    var allKeys: [Key] { [] }

    func contains(_ key: Key) -> Bool { true }
    func decodeNil(forKey key: Key) throws -> Bool { false }

    func decode(_ type: Bool.Type, forKey key: Key) throws -> Bool { try value(key) }
    func decode(_ type: String.Type, forKey key: Key) throws -> String { try value(key) }
    func decode(_ type: Double.Type, forKey key: Key) throws -> Double { try value(key) }
    func decode(_ type: Float.Type, forKey key: Key) throws -> Float { try value(key) }
    func decode(_ type: Int.Type, forKey key: Key) throws -> Int { try value(key) }
    func decode(_ type: Int8.Type, forKey key: Key) throws -> Int8 { 1 }
    func decode(_ type: Int16.Type, forKey key: Key) throws -> Int16 { 1 }
    func decode(_ type: Int32.Type, forKey key: Key) throws -> Int32 { 1 }
    func decode(_ type: Int64.Type, forKey key: Key) throws -> Int64 { 1 }
    func decode(_ type: UInt.Type, forKey key: Key) throws -> UInt { 1 }
    func decode(_ type: UInt8.Type, forKey key: Key) throws -> UInt8 { 1 }
    func decode(_ type: UInt16.Type, forKey key: Key) throws -> UInt16 { 1 }
    func decode(_ type: UInt32.Type, forKey key: Key) throws -> UInt32 { 1 }
    func decode(_ type: UInt64.Type, forKey key: Key) throws -> UInt64 { 1 }
    func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T { try value(key) }

    func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type, forKey key: Key) throws -> KeyedDecodingContainer<NestedKey> {
        KeyedDecodingContainer(SampleKeyedContainer<NestedKey>(decoder: decoder.child(key)))
    }

    func nestedUnkeyedContainer(forKey key: Key) throws -> any UnkeyedDecodingContainer {
        SampleUnkeyedContainer(decoder: decoder.child(key))
    }

    func superDecoder() throws -> any Decoder { decoder }
    func superDecoder(forKey key: Key) throws -> any Decoder { decoder.child(key) }

    private func value<T: Decodable>(_ key: Key) throws -> T {
        try decoder.child(key).sample(T.self)
    }
}

/// Arrays get one element, so the element type is compared too.
private struct SampleUnkeyedContainer: UnkeyedDecodingContainer {
    let decoder: SampleDecoder
    var codingPath: [any CodingKey] { decoder.codingPath }
    var count: Int? { 1 }
    var isAtEnd: Bool { currentIndex >= 1 }
    private(set) var currentIndex = 0

    init(decoder: SampleDecoder) { self.decoder = decoder }

    mutating func decodeNil() throws -> Bool { false }
    mutating func decode(_ type: Bool.Type) throws -> Bool { try next() }
    mutating func decode(_ type: String.Type) throws -> String { try next() }
    mutating func decode(_ type: Double.Type) throws -> Double { try next() }
    mutating func decode(_ type: Float.Type) throws -> Float { try next() }
    mutating func decode(_ type: Int.Type) throws -> Int { try next() }
    mutating func decode(_ type: Int8.Type) throws -> Int8 { currentIndex += 1; return 1 }
    mutating func decode(_ type: Int16.Type) throws -> Int16 { currentIndex += 1; return 1 }
    mutating func decode(_ type: Int32.Type) throws -> Int32 { currentIndex += 1; return 1 }
    mutating func decode(_ type: Int64.Type) throws -> Int64 { currentIndex += 1; return 1 }
    mutating func decode(_ type: UInt.Type) throws -> UInt { currentIndex += 1; return 1 }
    mutating func decode(_ type: UInt8.Type) throws -> UInt8 { currentIndex += 1; return 1 }
    mutating func decode(_ type: UInt16.Type) throws -> UInt16 { currentIndex += 1; return 1 }
    mutating func decode(_ type: UInt32.Type) throws -> UInt32 { currentIndex += 1; return 1 }
    mutating func decode(_ type: UInt64.Type) throws -> UInt64 { currentIndex += 1; return 1 }
    mutating func decode<T: Decodable>(_ type: T.Type) throws -> T { try next() }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type) throws -> KeyedDecodingContainer<NestedKey> {
        defer { currentIndex += 1 }
        return KeyedDecodingContainer(SampleKeyedContainer<NestedKey>(decoder: decoder.child(IndexKey(currentIndex))))
    }

    mutating func nestedUnkeyedContainer() throws -> any UnkeyedDecodingContainer {
        defer { currentIndex += 1 }
        return SampleUnkeyedContainer(decoder: decoder.child(IndexKey(currentIndex)))
    }

    mutating func superDecoder() throws -> any Decoder {
        defer { currentIndex += 1 }
        return decoder.child(IndexKey(currentIndex))
    }

    private mutating func next<T: Decodable>() throws -> T {
        defer { currentIndex += 1 }
        return try decoder.child(IndexKey(currentIndex)).sample(T.self)
    }
}

private struct SampleSingleValueContainer: SingleValueDecodingContainer {
    let decoder: SampleDecoder
    var codingPath: [any CodingKey] { decoder.codingPath }

    func decodeNil() -> Bool { false }
    func decode(_ type: Bool.Type) throws -> Bool { true }
    func decode(_ type: String.Type) throws -> String { "sample" }
    func decode(_ type: Double.Type) throws -> Double { 1 }
    func decode(_ type: Float.Type) throws -> Float { 1 }
    func decode(_ type: Int.Type) throws -> Int { 1 }
    func decode(_ type: Int8.Type) throws -> Int8 { 1 }
    func decode(_ type: Int16.Type) throws -> Int16 { 1 }
    func decode(_ type: Int32.Type) throws -> Int32 { 1 }
    func decode(_ type: Int64.Type) throws -> Int64 { 1 }
    func decode(_ type: UInt.Type) throws -> UInt { 1 }
    func decode(_ type: UInt8.Type) throws -> UInt8 { 1 }
    func decode(_ type: UInt16.Type) throws -> UInt16 { 1 }
    func decode(_ type: UInt32.Type) throws -> UInt32 { 1 }
    func decode(_ type: UInt64.Type) throws -> UInt64 { 1 }
    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        // One level deeper: wrappers (`Optional`) decode their content from this container.
        try SampleDecoder(codingPath: decoder.codingPath, depth: decoder.depth + 1).sample(T.self)
    }
}
