import Foundation
import Combine

enum StoredLocation {
    case standard
    
    func data(for key: String) -> Data? {
        switch self {
        case .standard:
            return UserDefaults.standard.data(forKey: key)
        }
    }
    
    func set(_ value: Data, for key: String) {
        switch self {
        case .standard:
            UserDefaults.standard.set(value, forKey: key)
        }
    }
}

@propertyWrapper
struct Stored<Value: Codable> {
    private let location: StoredLocation
    private let key: String
    private var publisher: Publisher
    
    var wrappedValue: Value {
        didSet {
            publisher.subject.send(wrappedValue)
            saveValue()
        }
    }
    
    var projectedValue: Publisher { publisher }
    
    init(wrappedValue: Value, key: String, in location: StoredLocation = .standard) {
        self.location = location
        self.key = key
        self.wrappedValue = Self.loadValue(for: key, in: location) ?? wrappedValue
        self.publisher = Publisher(self.wrappedValue)
    }
    
    private func saveValue() {
        guard let encodedValue = try? JSONEncoder().encode(wrappedValue) else { return }
        location.set(encodedValue, for: key)
    }
    
    private static func loadValue(for key: String, in location: StoredLocation) -> Value? {
        guard let data = location.data(for: key) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }
    
    static subscript<OuterSelf: ObservableObject>(
        _enclosingInstance observed: OuterSelf,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<OuterSelf, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<OuterSelf, Self>
    ) -> Value {
        get {
            observed[keyPath: storageKeyPath].wrappedValue
        }
        set {
            if let subject = observed.objectWillChange as? ObservableObjectPublisher {
                subject.send()
                observed[keyPath: storageKeyPath].wrappedValue = newValue
            }
        }
    }
}

extension Stored {
    struct Publisher: Combine.Publisher {
        typealias Output = Value
        typealias Failure = Never
        
        var subject: CurrentValueSubject<Value, Never>
        
        init(_ output: Output) {
            subject = .init(output)
        }
        
        func receive<S>(subscriber: S) where S: Subscriber, Self.Failure == S.Failure, Self.Output == S.Input {
            subject.subscribe(subscriber)
        }
    }
}
