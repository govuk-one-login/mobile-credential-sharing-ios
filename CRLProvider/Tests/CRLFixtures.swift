import Foundation
import SwiftASN1
import X509

@testable import CRLProvider

/// Test CRLs. The two fixtures were produced with `openssl ca -gencrl` (ecdsa-with-SHA384, a CRL
/// number and an authority-less issuer `CN=Test CRL Issuer, O=Test`); `make` builds variants that
/// OpenSSL won't produce.
enum CRLFixtures {
    struct Entry {
        var serial: Certificate.SerialNumber
        var revocationDate: Date = CRLFixtures.thisUpdate
        var extensions: [Certificate.Extension] = []
    }

    /// Serial `B87AFC64A1B2C3D4E5F60718293A4B5C6D7E8F90`: its high bit is set, so DER prefixes a zero byte.
    /// Serial 4097, which the first revoked entry uses. Built from bytes: the integer-literal
    /// initializer needs iOS 16.4.
    static let serial4097 = Certificate.SerialNumber(bytes: [0x10, 0x01])

    /// Any small serial, for built CRLs.
    static let serial7 = Certificate.SerialNumber(bytes: [0x07])

    static let highBitSerial = Certificate.SerialNumber(bytes: [
        0xB8, 0x7A, 0xFC, 0x64, 0xA1, 0xB2, 0xC3, 0xD4, 0xE5, 0xF6,
        0x07, 0x18, 0x29, 0x3A, 0x4B, 0x5C, 0x6D, 0x7E, 0x8F, 0x90
    ])

    /// CRL number 4096, no revoked certificates (the `revokedCertificates` field is absent).
    static let empty = Data(base64Encoded: """
    MIHhMGkCAQEwCgYIKoZIzj0EAwMwKTEYMBYGA1UEAwwPVGVzdCBDUkwgSXNzdWVyMQ0wCwYDVQQKDARUZXN0Fw0yNjEyMDIxNjM5\
    NDVaFw0yNjEyMDkxNjM5NDVaoA8wDTALBgNVHRQEBAICEAAwCgYIKoZIzj0EAwMDaAAwZQIwfhmSDa9EMCrzCNPHsRqiPxdZL37a\
    WZZptxnYm+FNLWAxZCrnihtowkCMfFzwEJ1iAjEA7pZsaABIL6oh19BEtGQa8h+hI2D8lWvF6BHjJer/g9zuwD5fBRO8oSDtVxBI\
    VyAJ
    """)!

    /// CRL number 4097. Revokes serial 4097 and `highBitSerial`, the second with reason Superseded.
    static let revoked = Data(base64Encoded: """
    MIIBLzCBtgIBATAKBggqhkjOPQQDAzApMRgwFgYDVQQDDA9UZXN0IENSTCBJc3N1ZXIxDTALBgNVBAoMBFRlc3QXDTI2MTIwMjE2\
    Mzk0NVoXDTI2MTIwOTE2Mzk0NVowSzATAgIQARcNMjcwMTAxMDAwMDAwWjA0AhUAuHr8ZKGyw9Tl9gcYKTpLXG1+j5AXDTI3MDEw\
    MTAwMDAwMFowDDAKBgNVHRUEAwoBBKAPMA0wCwYDVR0UBAQCAhABMAoGCCqGSM49BAMDA2gAMGUCMQDehSmEJCnYBRzE/C+izf2G\
    dDGHm+t088Zs5ZMay3X0Ha5/rRqnjAaZ9R5csby/p2UCMFsOYAoNmF3rdU8Oj/j6DQFqwNwoRnZW8eCnwMYcyDlpEz7GvOg+wgbz\
    rpnwJEDa8A==
    """)!

    static let ecdsaSHA384: ASN1ObjectIdentifier = [1, 2, 840, 10045, 4, 3, 3]
    static let ecdsaSHA256: ASN1ObjectIdentifier = [1, 2, 840, 10045, 4, 3, 2]
    static let crlNumberOID: ASN1ObjectIdentifier = [2, 5, 29, 20]
    /// An extension identifier the provider doesn't know.
    static let unknownOID: ASN1ObjectIdentifier = [1, 3, 6, 1, 4, 1, 99999, 1]

    static let thisUpdate = date(2026, 12, 2, 16, 39, 45)
    static let nextUpdate = date(2026, 12, 9, 16, 39, 45)

    /// Builds a DER `CertificateList`. The signature is not a real one: the provider doesn't check it.
    static func make(
        version: Int? = 1,
        tbsAlgorithm: ASN1ObjectIdentifier = ecdsaSHA384,
        outerAlgorithm: ASN1ObjectIdentifier = ecdsaSHA384,
        nextUpdate: Date? = CRLFixtures.nextUpdate,
        entries: [Entry]? = nil,
        extensions: [Certificate.Extension]? = nil
    ) throws -> Data {
        var tbs = DER.Serializer()
        try tbs.appendConstructedNode(identifier: .sequence) { coder in
            if let version { try coder.serialize(version) }
            try coder.appendConstructedNode(identifier: .sequence) { try $0.serialize(tbsAlgorithm) }
            try coder.serialize(DistinguishedName { CommonName("Test CRL Issuer") })
            try coder.serialize(try GeneralizedTime(time: thisUpdate))
            if let nextUpdate { try coder.serialize(try GeneralizedTime(time: nextUpdate)) }
            if let entries {
                try coder.appendConstructedNode(identifier: .sequence) { list in
                    for entry in entries {
                        try list.appendConstructedNode(identifier: .sequence) { item in
                            try item.serialize(entry.serial.bytes)
                            try item.serialize(try GeneralizedTime(time: entry.revocationDate))
                            if !entry.extensions.isEmpty {
                                try item.serializeSequenceOf(entry.extensions)
                            }
                        }
                    }
                }
            }
            if let extensions {
                try coder.serialize(explicitlyTaggedWithTagNumber: 0, tagClass: .contextSpecific) {
                    try $0.serializeSequenceOf(extensions)
                }
            }
        }

        var list = DER.Serializer()
        try list.appendConstructedNode(identifier: .sequence) { coder in
            coder.serialize(try DER.parse(tbs.serializedBytes))
            try coder.appendConstructedNode(identifier: .sequence) { try $0.serialize(outerAlgorithm) }
            try coder.serialize(ASN1BitString(bytes: [0x30, 0x03, 0x02, 0x01, 0x01][...]))
        }
        return Data(list.serializedBytes)
    }

    static func crlNumberExtension(_ number: [UInt8], critical: Bool = false) throws -> Certificate.Extension {
        var serializer = DER.Serializer()
        try serializer.serialize(ArraySlice(number))
        return Certificate.Extension(oid: crlNumberOID, critical: critical, value: serializer.serializedBytes[...])
    }

    static func extensionWithOpaqueValue(oid: ASN1ObjectIdentifier, critical: Bool) -> Certificate.Extension {
        Certificate.Extension(oid: oid, critical: critical, value: [0x05, 0x00][...])
    }

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second
        ))!
    }
}

private extension GeneralizedTime {
    init(time: Date) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: time)
        try self.init(
            year: c.year!, month: c.month!, day: c.day!,
            hours: c.hour!, minutes: c.minute!, seconds: c.second!, fractionalSeconds: 0
        )
    }
}
