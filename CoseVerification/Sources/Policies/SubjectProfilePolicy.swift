import SwiftASN1
import X509

/// Requires every certificate's subject to carry a `commonName` and a `countryName`,
/// the `countryName` must be two uppercase chars A-Z.
///
/// This is a common rule: it applies to the end-entity, every intermediate, and the trusted root
/// (appended by the ``X509/Verifier`` before policy evaluation).
///
/// Fails with the diagnostic ``CertificateProfileReason/subject``.
struct SubjectProfilePolicy: VerifierPolicy {
    let verifyingCriticalExtensions: [ASN1ObjectIdentifier] = []

    func chainMeetsPolicyRequirements(chain: UnverifiedCertificateChain) -> PolicyEvaluationResult {
        for certificate in chain where !subjectMeetsProfile(certificate) {
            return .failsToMeetPolicy(reason: CertificateProfileReason.subject)
        }
        return .meetsPolicy
    }

    /// True when the subject has a `commonName` attribute and a valid `countryName`, the
    /// country name must be two uppercase chars A-Z.
    private func subjectMeetsProfile(_ certificate: Certificate) -> Bool {
        let relativeNames = Array(certificate.subject).flatMap { Array($0) }

        // TODO: DCMAW-25245 Uncomment this, update doc comment
        //        // country must be first
        //        guard let country = relativeNames.first,
        //              country.type == .RDNAttributeType.countryName else {
        //            return false
        //        }

        // TODO: DCMAW-25245 delete this
        guard let country = relativeNames.first(where: { $0.type == .RDNAttributeType.countryName })
                else { return false }

        // country code must be 2 uppercase chars
        guard let countryCode = String(country.value)?.utf8,
              countryCode.count == 2,
                countryCode.allSatisfy({ (0x41...0x5A).contains($0) }) else {
                  return false
        }

        // must have a common name
        return relativeNames.contains { $0.type == .RDNAttributeType.commonName }
    }
}
