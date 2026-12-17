import Foundation
import SwiftASN1
import X509

/// A decoded certificate revocation list (RFC 5280 §5).
///
/// This is parsed data only. It is neither authenticated nor checked against a certificate
/// profile: a list with no `nextUpdate`, dates in the future or past, or extensions the provider
/// doesn't understand is still produced. `CoseVerification` evaluates those.
///
/// The original DER and the exact signed `TBSCertList` bytes are retained, so signature
/// verification uses the bytes that were signed and never a re-encoding of this model. Integers keep
/// full precision, and every extension, known or not, is kept with its critical flag and value.
///
/// Constructed only by ``init(derEncoded:)``: the memberwise initialisers here and on the nested
/// types are private, so a `ParsedCRL` always comes from decoding. All properties are immutable value
/// types.
struct ParsedCRL: Sendable, Equatable {
    /// An `AlgorithmIdentifier`, with its parameters kept as encoded.
    struct AlgorithmIdentifier: Sendable, Equatable {
        let algorithm: ASN1ObjectIdentifier
        /// The complete DER encoding of the parameters, or `nil` if the field is absent.
        let parameters: Data?

        private init(algorithm: ASN1ObjectIdentifier, parameters: Data?) {
            self.algorithm = algorithm
            self.parameters = parameters
        }
    }

    /// An entry in `revokedCertificates`.
    struct RevokedCertificate: Sendable, Equatable {
        let serialNumber: Certificate.SerialNumber
        let revocationDate: Date
        /// The entry's extensions, in encoded order, including unknown ones.
        let extensions: [Certificate.Extension]

        private init(serialNumber: Certificate.SerialNumber, revocationDate: Date, extensions: [Certificate.Extension]) {
            self.serialNumber = serialNumber
            self.revocationDate = revocationDate
            self.extensions = extensions
        }
    }

    /// The complete original DER encoding.
    let derEncoded: Data
    /// The exact DER bytes of the `TBSCertList`, which is what the signature covers.
    let tbsCertListDER: Data

    /// The `version` field, or `nil` if absent (which means v1).
    let version: Int?
    /// The algorithm inside the signed `TBSCertList`.
    let tbsSignatureAlgorithm: AlgorithmIdentifier
    /// The algorithm in the outer `CertificateList`.
    let signatureAlgorithm: AlgorithmIdentifier

    let issuer: DistinguishedName
    /// The exact DER bytes of the issuer name.
    let issuerDER: Data

    let thisUpdate: Date
    let nextUpdate: Date?

    /// The content bytes of the CRL number extension, big-endian, at full precision. `nil` if the
    /// list has no CRL number.
    let crlNumber: Data?

    /// The revoked entries in encoded order. Empty if the list revokes nothing.
    let revokedCertificates: [RevokedCertificate]
    /// The CRL extensions in encoded order, including unknown ones.
    let extensions: [Certificate.Extension]

    /// The signature bytes, with `signaturePaddingBits` unused bits at the end.
    let signature: Data
    let signaturePaddingBits: Int

    private init(
        derEncoded: Data,
        tbsCertListDER: Data,
        version: Int?,
        tbsSignatureAlgorithm: AlgorithmIdentifier,
        signatureAlgorithm: AlgorithmIdentifier,
        issuer: DistinguishedName,
        issuerDER: Data,
        thisUpdate: Date,
        nextUpdate: Date?,
        crlNumber: Data?,
        revokedCertificates: [RevokedCertificate],
        extensions: [Certificate.Extension],
        signature: Data,
        signaturePaddingBits: Int
    ) {
        self.derEncoded = derEncoded
        self.tbsCertListDER = tbsCertListDER
        self.version = version
        self.tbsSignatureAlgorithm = tbsSignatureAlgorithm
        self.signatureAlgorithm = signatureAlgorithm
        self.issuer = issuer
        self.issuerDER = issuerDER
        self.thisUpdate = thisUpdate
        self.nextUpdate = nextUpdate
        self.crlNumber = crlNumber
        self.revokedCertificates = revokedCertificates
        self.extensions = extensions
        self.signature = signature
        self.signaturePaddingBits = signaturePaddingBits
    }
}

extension ParsedCRL {
    private struct TBS {
        var version: Int?
        var algorithm: AlgorithmIdentifier
        var issuer: DistinguishedName
        var issuerDER: Data
        var thisUpdate: Date
        var nextUpdate: Date?
        var revoked: [RevokedCertificate]
        var extensions: [Certificate.Extension]
        var crlNumber: Data?
    }

    /// Decodes a DER-encoded `CertificateList`.
    ///
    /// - Throws: An error if the bytes are not a DER `CertificateList`. Only the encoding is checked.
    init(derEncoded data: Data) throws {
        let bytes = Array(data)
        let root = try DER.parse(bytes)

        self = try DER.sequence(root, identifier: .sequence) { nodes in
            guard let tbsNode = nodes.next() else {
                throw ASN1Error.invalidASN1Object(reason: "Missing tbsCertList")
            }
            let outerAlgorithm = try AlgorithmIdentifier(derEncoded: &nodes)
            let signatureBits = try ASN1BitString(derEncoded: &nodes)
            let tbs = try Self.parseTBS(tbsNode)

            return ParsedCRL(
                derEncoded: data,
                tbsCertListDER: Data(tbsNode.encodedBytes),
                version: tbs.version,
                tbsSignatureAlgorithm: tbs.algorithm,
                signatureAlgorithm: outerAlgorithm,
                issuer: tbs.issuer,
                issuerDER: tbs.issuerDER,
                thisUpdate: tbs.thisUpdate,
                nextUpdate: tbs.nextUpdate,
                crlNumber: tbs.crlNumber,
                revokedCertificates: tbs.revoked,
                extensions: tbs.extensions,
                signature: Data(signatureBits.bytes),
                signaturePaddingBits: signatureBits.paddingBits
            )
        }
    }

    private static func parseTBS(_ node: ASN1Node) throws -> TBS {
        try DER.sequence(node, identifier: .sequence) { nodes in
            let version = nextIs(.integer, nodes) ? try Int(derEncoded: &nodes) : nil
            let algorithm = try AlgorithmIdentifier(derEncoded: &nodes)

            guard let issuerNode = nodes.next() else {
                throw ASN1Error.invalidASN1Object(reason: "Missing issuer")
            }
            let issuer = try DistinguishedName(derEncoded: issuerNode)

            let thisUpdate = try parseTime(&nodes)
            let nextUpdate = nextIsTime(nodes) ? try parseTime(&nodes) : nil

            var revoked: [RevokedCertificate] = []
            if nextIs(.sequence, nodes), let listNode = nodes.next() {
                revoked = try DER.sequence(of: RevokedCertificate.self, identifier: .sequence, rootNode: listNode)
            }

            let extensions = try DER.optionalExplicitlyTagged(
                &nodes,
                tagNumber: 0,
                tagClass: .contextSpecific
            ) { node in
                try DER.sequence(of: Certificate.Extension.self, identifier: .sequence, rootNode: node)
            } ?? []

            return TBS(
                version: version,
                algorithm: algorithm,
                issuer: issuer,
                issuerDER: Data(issuerNode.encodedBytes),
                thisUpdate: thisUpdate,
                nextUpdate: nextUpdate,
                revoked: revoked,
                extensions: extensions,
                crlNumber: try extensions.first { $0.oid == ASN1ObjectIdentifier.crlNumberOID }.map(Self.parseCRLNumber)
            )
        }
    }

    private static func parseCRLNumber(_ ext: Certificate.Extension) throws -> Data {
        let node = try DER.parse(Array(ext.value))
        return Data(try Certificate.SerialNumber(bytes: ArraySlice<UInt8>(derEncoded: node)).bytes)
    }

    // MARK: - Helpers

    /// Whether the next node has `identifier`, without consuming it.
    private static func nextIs(_ identifier: ASN1Identifier, _ nodes: ASN1NodeCollection.Iterator) -> Bool {
        var copy = nodes
        return copy.next()?.identifier == identifier
    }

    private static func nextIsTime(_ nodes: ASN1NodeCollection.Iterator) -> Bool {
        var copy = nodes
        guard let identifier = copy.next()?.identifier else { return false }
        return identifier == .utcTime || identifier == .generalizedTime
    }

    fileprivate static func parseTime(_ nodes: inout ASN1NodeCollection.Iterator) throws -> Date {
        guard let node = nodes.next() else {
            throw ASN1Error.invalidASN1Object(reason: "Missing time")
        }
        return try parseTime(node)
    }

    fileprivate static func parseTime(_ node: ASN1Node) throws -> Date {
        let components: DateComponents
        var fraction = 0.0
        switch node.identifier {
        case .utcTime:
            let time = try UTCTime(derEncoded: node)
            components = DateComponents(
                year: time.year, month: time.month, day: time.day,
                hour: time.hours, minute: time.minutes, second: time.seconds
            )
        case .generalizedTime:
            let time = try GeneralizedTime(derEncoded: node)
            fraction = time.fractionalSeconds
            components = DateComponents(
                year: time.year, month: time.month, day: time.day,
                hour: time.hours, minute: time.minutes, second: time.seconds
            )
        default:
            throw ASN1Error.unexpectedFieldType(node.identifier)
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        guard let date = calendar.date(from: components) else {
            throw ASN1Error.invalidASN1Object(reason: "Invalid time")
        }
        return date.addingTimeInterval(fraction)
    }
}

extension ParsedCRL.AlgorithmIdentifier: DERParseable {
    init(derEncoded node: ASN1Node) throws {
        self = try DER.sequence(node, identifier: .sequence) { nodes in
            let algorithm = try ASN1ObjectIdentifier(derEncoded: &nodes)
            let parameters = nodes.next().map { Data($0.encodedBytes) }
            return ParsedCRL.AlgorithmIdentifier(algorithm: algorithm, parameters: parameters)
        }
    }
}

extension ParsedCRL.RevokedCertificate: DERParseable {
    init(derEncoded node: ASN1Node) throws {
        self = try DER.sequence(node, identifier: .sequence) { nodes in
            let serial = try Certificate.SerialNumber(bytes: ArraySlice<UInt8>(derEncoded: &nodes))
            let date = try ParsedCRL.parseTime(&nodes)
            var extensions: [Certificate.Extension] = []
            if let extensionsNode = nodes.next() {
                extensions = try DER.sequence(of: Certificate.Extension.self, identifier: .sequence, rootNode: extensionsNode)
            }
            return ParsedCRL.RevokedCertificate(serialNumber: serial, revocationDate: date, extensions: extensions)
        }
    }
}

private extension ASN1ObjectIdentifier {
    /// The CRL number extension, `id-ce-cRLNumber`.
    static let crlNumberOID: ASN1ObjectIdentifier = [2, 5, 29, 20]
}
