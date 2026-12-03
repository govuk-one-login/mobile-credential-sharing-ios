@testable import CoseVerification
import Foundation
import Testing
import X509

// MARK: - Shared support

private typealias Factory = ProfileCertificateFactory
private typealias Spec = ProfileCertificateFactory.CertificateSpec

enum SubjectTestPosition: String, CaseIterable, CustomTestStringConvertible {
    case root, intermediate, leaf
    var testDescription: String { rawValue }
}

enum SubjectTestRole: String, CaseIterable, CustomTestStringConvertible {
    case issuerAuth, readerAuth
    var testDescription: String { rawValue }
    var validatorRole: CertificateProfileValidator.Role {
        self == .issuerAuth ? .issuerAuth : .readerAuth
    }
}

private func specs(for role: SubjectTestRole) -> (root: Spec, intermediate: Spec, leaf: Spec) {
    role == .issuerAuth ? Factory.issuerAuthSpecs() : Factory.readerAuthSpecs()
}

private func build(
    role: SubjectTestRole,
    position: SubjectTestPosition,
    mutate: (inout Spec) -> Void
) throws -> CertificatePathValidator.ValidatedPath {
    var specs = specs(for: role)
    switch position {
    case .root: mutate(&specs.root)
    case .intermediate: mutate(&specs.intermediate)
    case .leaf: mutate(&specs.leaf)
    }
    return try Factory.build(root: specs.root, intermediate: specs.intermediate, leaf: specs.leaf)
}

private func expectApproved(
    role: SubjectTestRole,
    position: SubjectTestPosition = .leaf,
    sourceLocation: SourceLocation = #_sourceLocation,
    mutate: (inout Spec) -> Void
) async throws {
    let built = try build(role: role, position: position, mutate: mutate)
    let key = try await CertificateProfileValidator.validate(validatedPath: built, role: role.validatorRole)
    #expect(key == built.path[0].publicKey, sourceLocation: sourceLocation)
}

private func expectSubjectViolation(
    role: SubjectTestRole,
    position: SubjectTestPosition = .leaf,
    sourceLocation: SourceLocation = #_sourceLocation,
    mutate: (inout Spec) -> Void
) async throws {
    let built = try build(role: role, position: position, mutate: mutate)
    await expectSubjectViolation(built, role: role.validatorRole, sourceLocation: sourceLocation)
}

private func expectSubjectViolation(
    _ built: CertificatePathValidator.ValidatedPath,
    role: CertificateProfileValidator.Role,
    sourceLocation: SourceLocation = #_sourceLocation
) async {
    await #expect(sourceLocation: sourceLocation) {
        _ = try await CertificateProfileValidator.validate(validatedPath: built, role: role)
    } throws: { error in
        error as? CoseVerificationFailure == .certificateProfileViolation(reason: CertificateProfileReason.subject)
    }
}

// MARK: - Country code (live)

/// Tests for the subject rules of ``CertificateProfileValidator`` (DCMAW-24965): `commonName` present,
/// and `countryName` present and a two-letter uppercase code (no longer required to equal `GB`).
///
/// The rules are common, so they are exercised for both roles and for every certificate in the chain.
/// The "Country is the most significant RDN" rule is deferred (see ``SubjectProfileOrderingTests``).
@Suite("Subject profile policy (C6.1)")
struct SubjectProfilePolicyTests {
    // MARK: AC1: valid 2-letter country

    @Test("A valid 2-letter country code is approved", arguments: ["GB", "US", "FR", "ZZ"], SubjectTestRole.allCases)
    func validCountry(country: String, role: SubjectTestRole) async throws {
        try await expectApproved(role: role) { $0.countryName = country }
    }

    @Test("A non-GB country is approved at every position in the chain",
          arguments: SubjectTestPosition.allCases, SubjectTestRole.allCases)
    func nonGBCountryAtEveryPosition(position: SubjectTestPosition, role: SubjectTestRole) async throws {
        try await expectApproved(role: role, position: position) { $0.countryName = "US" }
    }

    @Test("Mixed countries across the chain are approved", arguments: SubjectTestRole.allCases)
    func mixedCountriesApproved(role: SubjectTestRole) async throws {
        var specs = specs(for: role)
        specs.root.countryName = "GB"
        specs.intermediate.countryName = "US"
        specs.leaf.countryName = "FR"
        let built = try Factory.build(root: specs.root, intermediate: specs.intermediate, leaf: specs.leaf)

        _ = try await CertificateProfileValidator.validate(validatedPath: built, role: role.validatorRole)
    }

    @Test("A compliant two-certificate chain (root → leaf) with a non-GB country is approved")
    func noIntermediateApproved() async throws {
        var specs = Factory.issuerAuthSpecs()
        specs.root.countryName = "US"
        specs.leaf.countryName = "FR"
        let built = try Factory.build(root: specs.root, intermediate: nil, leaf: specs.leaf)

        _ = try await CertificateProfileValidator.validate(validatedPath: built, role: .issuerAuth)
    }

    // MARK: AC2: not a valid 2-letter country

    @Test("A country that is not a 2-letter code fails with the Subject diagnostic",
          arguments: ["", "G", "GBR", "UNITED KINGDOM", "gb", "Gb", "G1", "12", "G "],
          SubjectTestRole.allCases)
    func invalidCountry(country: String, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role) { $0.countryName = country }
    }

    @Test("An invalid country fails at every position in the chain",
          arguments: SubjectTestPosition.allCases, SubjectTestRole.allCases)
    func invalidCountryAtEveryPosition(position: SubjectTestPosition, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role, position: position) { $0.countryName = "GBR" }
    }

    @Test("A two-certificate chain (root → leaf) with an invalid leaf country fails")
    func noIntermediateInvalidCountry() async throws {
        var specs = Factory.issuerAuthSpecs()
        specs.leaf.countryName = "GBR"
        let built = try Factory.build(root: specs.root, intermediate: nil, leaf: specs.leaf)

        await expectSubjectViolation(built, role: .issuerAuth)
    }

    // MARK: Presence

    @Test("A missing countryName fails with the Subject diagnostic",
          arguments: SubjectTestPosition.allCases, SubjectTestRole.allCases)
    func missingCountry(position: SubjectTestPosition, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role, position: position) { $0.countryName = nil }
    }

    @Test("A missing commonName fails with the Subject diagnostic",
          arguments: SubjectTestPosition.allCases, SubjectTestRole.allCases)
    func missingCommonName(position: SubjectTestPosition, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role, position: position) { $0.commonName = nil }
    }

    @Test("A subject with neither countryName nor commonName fails with the Subject diagnostic")
    func missingBoth() async throws {
        try await expectSubjectViolation(role: .issuerAuth) {
            $0.countryName = nil
            $0.commonName = nil
        }
    }

    @Test("Extra RDNs (organisation) alongside a valid country and commonName are approved",
          arguments: SubjectTestRole.allCases)
    func extraRDNsApproved(role: SubjectTestRole) async throws {
        try await expectApproved(role: role) {
            $0.subjectOrder = [.countryName, .organizationName, .commonName]
        }
    }
}

// MARK: - Country must be the most significant RDN (deferred)

// TODO: DCMAW-25245 Re-enable when the ordering check is reinstated
/// Country-first ordering. Deferred until upstream certificate services have deployed certificates
/// with `C=` first. Re-enable (remove `.disabled`) together with the commented-out ordering guard in
/// `SubjectProfilePolicy`.
@Suite("Subject profile policy: C= must be the most significant RDN (C6.1)",
       .disabled("DCMAW-25245: country-first ordering is deferred"))
struct SubjectProfileOrderingTests {
    @Test("Country first followed by further RDNs is approved", arguments: SubjectTestRole.allCases)
    func countryFirstWithOtherRDNs(role: SubjectTestRole) async throws {
        try await expectApproved(role: role) {
            $0.subjectOrder = [.countryName, .organizationName, .commonName]
        }
    }

    @Test("Ticket example: C=GB, O=GOVUK, CN=Reader CA is approved")
    func ticketExampleGB() async throws {
        try await expectApproved(role: .readerAuth, position: .root) {
            $0.countryName = "GB"
            $0.organizationName = "GOVUK"
            $0.commonName = "Reader CA"
            $0.subjectOrder = [.countryName, .organizationName, .commonName]
        }
    }

    @Test("Ticket example: C=US, O=Department of Motor Vehicles, CN=Issuer CA is approved")
    func ticketExampleUS() async throws {
        try await expectApproved(role: .issuerAuth, position: .root) {
            $0.countryName = "US"
            $0.organizationName = "Department of Motor Vehicles"
            $0.commonName = "Issuer CA"
            $0.subjectOrder = [.countryName, .organizationName, .commonName]
        }
    }

    @Test("A valid country preceded by CN fails with the Subject diagnostic",
          arguments: SubjectTestRole.allCases)
    func validCountryAfterCommonName(role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role) { $0.subjectOrder = [.commonName, .countryName] }
    }

    @Test("A valid country preceded by O fails with the Subject diagnostic",
          arguments: SubjectTestRole.allCases)
    func validCountryAfterOrganization(role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role) {
            $0.subjectOrder = [.organizationName, .countryName, .commonName]
        }
    }

    @Test("Country in last position fails with the Subject diagnostic", arguments: SubjectTestRole.allCases)
    func validCountryLast(role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role) {
            $0.subjectOrder = [.organizationName, .commonName, .countryName]
        }
    }

    @Test("Ticket example: CN=Issuer CA, C=US, O=... fails with the Subject diagnostic")
    func ticketExampleInvalidOrdering() async throws {
        try await expectSubjectViolation(role: .issuerAuth, position: .root) {
            $0.countryName = "US"
            $0.organizationName = "Department of Motor Vehicles"
            $0.commonName = "Issuer CA"
            $0.subjectOrder = [.commonName, .countryName, .organizationName]
        }
    }

    @Test("Wrong ordering is rejected at every position in the chain",
          arguments: SubjectTestPosition.allCases, SubjectTestRole.allCases)
    func wrongOrderingAtEveryPosition(position: SubjectTestPosition, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role, position: position) {
            $0.subjectOrder = [.commonName, .countryName]
        }
    }

    @Test("An invalid country code not listed first fails with the Subject diagnostic",
          arguments: ["", "GBR", "gb", "G1"], SubjectTestRole.allCases)
    func invalidCountryNotFirst(country: String, role: SubjectTestRole) async throws {
        try await expectSubjectViolation(role: role) {
            $0.countryName = country
            $0.subjectOrder = [.commonName, .countryName]
        }
    }

    @Test("A two-certificate chain (root → leaf) with a mis-ordered leaf subject fails")
    func noIntermediateMisorderedLeaf() async throws {
        var specs = Factory.issuerAuthSpecs()
        specs.leaf.subjectOrder = [.commonName, .countryName]
        let built = try Factory.build(root: specs.root, intermediate: nil, leaf: specs.leaf)

        await expectSubjectViolation(built, role: .issuerAuth)
    }
}
