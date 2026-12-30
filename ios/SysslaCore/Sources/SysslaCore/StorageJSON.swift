import Foundation

/// JSON as it is written to the data repository and to the device.
public enum StorageJSON {
    public static func encode(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Timestamp.string(from: date))
        }
        return try encoder.encode(value) + Data("\n".utf8)
    }

    public static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = Timestamp.date(from: text) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "\(text) is not an ISO 8601 timestamp")
            }
            return date
        }
        return try decoder.decode(type, from: data)
    }
}

enum Timestamp {
    static func date(from text: String) -> Date? {
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        let date = (try? withFraction.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
        return date?.roundedToMillisecond
    }

    /// Formats the milliseconds separately, because the system formatter cuts them off
    /// instead of rounding and can turn .123 into .122.
    static func string(from date: Date) -> String {
        let milliseconds = date.millisecondsSince1970
        let fraction = ((milliseconds % 1000) + 1000) % 1000
        let seconds = Date(timeIntervalSince1970: Double((milliseconds - fraction) / 1000))
        let padded = String(1000 + fraction).dropFirst()
        return seconds.formatted(Date.ISO8601FormatStyle()).dropLast() + ".\(padded)Z"
    }
}

extension Date {
    var millisecondsSince1970: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }

    /// Stored timestamps have millisecond precision. Rounding first keeps a date equal to
    /// itself after it has been saved and read back.
    public var roundedToMillisecond: Date {
        Date(timeIntervalSince1970: Double(millisecondsSince1970) / 1000)
    }
}
