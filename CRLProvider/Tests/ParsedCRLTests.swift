import Foundation
import SwiftASN1
import Testing
import X509

@testable import CRLProvider

@Suite("ParsedCRL decoding")
struct ParsedCRLTests {
    struct MalformedInput: CustomTestStringConvertible, Sendable {
        let name: String
        let data: Data
        var testDescription: String { name }
    }

    static let malformedInputs: [MalformedInput] = {
        let good = CRLFixtures.revoked
        return [
            MalformedInput(name: "empty", data: Data()),
            MalformedInput(name: "text", data: Data("not a crl".utf8)),
            MalformedInput(name: "truncated", data: good.prefix(good.count - 10)),
            MalformedInput(name: "wrong outer tag", data: Data([0x31]) + good.dropFirst()),
            MalformedInput(name: "trailing bytes", data: good + Data([0x00])),
            MalformedInput(name: "outer sequence only", data: Data([0x30, 0x00])),
            MalformedInput(name: "no signature", data: Data([0x30, 0x02, 0x30, 0x00]))
        ]
    }()

    // MARK: - Real CRLs

    @Test("Decodes a CRL with revoked certificates")
    func decodesRevokedCRL() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.revoked)

        #expect(crl.version == 1)
        #expect(try crl.issuer == DistinguishedName { CommonName("Test CRL Issuer"); OrganizationName("Test") })
        #expect(crl.thisUpdate == CRLFixtures.thisUpdate)
        #expect(crl.nextUpdate == CRLFixtures.nextUpdate)
        #expect(crl.crlNumber == Data([0x10, 0x01]))
        #expect(crl.tbsSignatureAlgorithm.algorithm == CRLFixtures.ecdsaSHA384)
        #expect(crl.signatureAlgorithm.algorithm == CRLFixtures.ecdsaSHA384)
        #expect(crl.signaturePaddingBits == 0)
        #expect(crl.extensions.map(\.oid) == [CRLFixtures.crlNumberOID])
        #expect(crl.revokedCertificates.map(\.serialNumber) == [CRLFixtures.serial4097, CRLFixtures.highBitSerial])
        let revoked = CRLFixtures.date(2027, 1, 1, 0, 0, 0)
        #expect(crl.revokedCertificates.map(\.revocationDate) == [revoked, revoked])
        #expect(crl.revokedCertificates[0].extensions.isEmpty)
        #expect(crl.revokedCertificates[1].extensions.map(\.oid) == [[2, 5, 29, 21]])
    }

    @Test("A CRL with no revokedCertificates field decodes with no entries")
    func decodesEmptyCRL() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.empty)

        #expect(crl.revokedCertificates.isEmpty)
        #expect(crl.crlNumber == Data([0x10, 0x00]))
    }

    @Test("Retains the original DER and the exact signed TBSCertList bytes")
    func retainsSignedBytes() throws {
        let der = CRLFixtures.revoked
        let crl = try ParsedCRL(derEncoded: der)

        #expect(crl.derEncoded == der)
        // The TBSCertList is the first element of the outer SEQUENCE: 4 header bytes, then the content.
        #expect(der[4..<(4 + crl.tbsCertListDER.count)] == crl.tbsCertListDER)
        #expect(crl.tbsCertListDER.first == 0x30)
    }

    @Test("A serial number with its high bit set matches the same certificate serial number")
    func highBitSerialMatchesCertificateSerial() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.revoked)

        #expect(crl.revokedCertificates.contains { $0.serialNumber == CRLFixtures.highBitSerial })
    }

    // MARK: - Built CRLs: fields the provider does not judge

    @Test("A missing nextUpdate decodes, for CoseVerification to evaluate")
    func missingNextUpdateDecodes() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.make(nextUpdate: nil))

        #expect(crl.nextUpdate == nil)
        #expect(crl.thisUpdate == CRLFixtures.thisUpdate)
    }

    @Test("A missing version decodes as nil")
    func missingVersionDecodes() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.make(version: nil))

        #expect(crl.version == nil)
    }

    @Test("A missing CRL number decodes as nil")
    func missingCRLNumberDecodes() throws {
        let crl = try ParsedCRL(derEncoded: CRLFixtures.make(extensions: []))

        #expect(crl.crlNumber == nil)
    }

    @Test("A CRL number wider than a fixed-width integer keeps full precision")
    func wideCRLNumberKeepsPrecision() throws {
        let number = [0x7F] + [UInt8](repeating: 0xAB, count: 19)
        let der = try CRLFixtures.make(extensions: [CRLFixtures.crlNumberExtension(number)])

        let crl = try ParsedCRL(derEncoded: der)

        #expect(crl.crlNumber == Data(number))
    }

    @Test("A mismatch between the inner and outer algorithms decodes, with both retained")
    func mismatchedAlgorithmsDecode() throws {
        let der = try CRLFixtures.make(tbsAlgorithm: CRLFixtures.ecdsaSHA384, outerAlgorithm: CRLFixtures.ecdsaSHA256)

        let crl = try ParsedCRL(derEncoded: der)

        #expect(crl.tbsSignatureAlgorithm.algorithm == CRLFixtures.ecdsaSHA384)
        #expect(crl.signatureAlgorithm.algorithm == CRLFixtures.ecdsaSHA256)
    }

    @Test("Algorithm parameters are retained as encoded")
    func algorithmParametersAreRetained() throws {
        // ecdsa-with-SHA384 has no parameters; they are `nil`, not an encoded NULL.
        let crl = try ParsedCRL(derEncoded: CRLFixtures.revoked)

        #expect(crl.signatureAlgorithm.parameters == nil)
    }

    @Test("Unknown extensions, critical or not, are retained with their flags and values")
    func unknownExtensionsAreRetained() throws {
        let critical = CRLFixtures.extensionWithOpaqueValue(oid: CRLFixtures.unknownOID, critical: true)
        let plain = CRLFixtures.extensionWithOpaqueValue(oid: [1, 3, 6, 1, 4, 1, 99999, 2], critical: false)
        let entry = CRLFixtures.Entry(serial: CRLFixtures.serial7, extensions: [critical])

        let crl = try ParsedCRL(derEncoded: CRLFixtures.make(entries: [entry], extensions: [critical, plain]))

        #expect(crl.extensions == [critical, plain])
        #expect(crl.revokedCertificates.first?.extensions == [critical])
    }

    @Test("Dates, past or future, decode without being judged")
    func datesAreNotJudged() throws {
        let entry = CRLFixtures.Entry(serial: CRLFixtures.serial7, revocationDate: CRLFixtures.date(2100, 1, 1, 0, 0, 0))

        let crl = try ParsedCRL(derEncoded: CRLFixtures.make(entries: [entry]))

        #expect(crl.revokedCertificates.first?.revocationDate == CRLFixtures.date(2100, 1, 1, 0, 0, 0))
    }

    // MARK: - Malformed encodings

    @Test("Bytes that are not a valid CRL encoding throw", arguments: malformedInputs)
    func malformedInputThrows(input: MalformedInput) {
        #expect(throws: (any Error).self) {
            _ = try ParsedCRL(derEncoded: input.data)
        }
    }
}
